(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INSUFFICIENT_FUNDS (err u400))
(define-constant ERR_INVALID_AMOUNT (err u402))

(define-constant ERR_SELF_REFERRAL (err u403))
(define-constant REFERRAL_REWARD_BPS  u300)

(define-data-var platform-fee-percentage uint u500)

(define-map articles
  { article-id: uint }
  { 
    journalist: principal,
    source: (optional principal),
    price: uint,
    total-reads: uint,
    created-at: uint,
    active: bool
  }
)

(define-map article-access
  { reader: principal, article-id: uint }
  { purchased-at: uint, expires-at: uint }
)

(define-map journalist-earnings
  { journalist: principal }
  { total-earned: uint, withdrawable: uint }
)

(define-map source-earnings
  { source: principal }
  { total-earned: uint, withdrawable: uint }
)

(define-data-var next-article-id uint u1)

(define-read-only (get-article (article-id uint))
  (map-get? articles { article-id: article-id })
)

(define-read-only (has-access (reader principal) (article-id uint))
  (match (map-get? article-access { reader: reader, article-id: article-id })
    access (< stacks-block-height (get expires-at access))
    false
  )
)

(define-read-only (get-journalist-earnings (journalist principal))
  (default-to { total-earned: u0, withdrawable: u0 }
    (map-get? journalist-earnings { journalist: journalist })
  )
)

(define-read-only (get-source-earnings (source principal))
  (default-to { total-earned: u0, withdrawable: u0 }
    (map-get? source-earnings { source: source })
  )
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-public (publish-article (price uint) (source (optional principal)))
  (let
    (
      (article-id (var-get next-article-id))
      (current-height stacks-block-height)
    )
    (asserts! (> price u0) ERR_INVALID_AMOUNT)
    (map-set articles
      { article-id: article-id }
      {
        journalist: tx-sender,
        source: source,
        price: price,
        total-reads: u0,
        created-at: current-height,
        active: true
      }
    )
    (var-set next-article-id (+ article-id u1))
    (ok article-id)
  )
)

(define-public (purchase-access (article-id uint))
  (let
    (
      (article (unwrap! (get-article article-id) ERR_NOT_FOUND))
      (price (get price article))
      (journalist (get journalist article))
      (source (get source article))
      (platform-fee (/ (* price (var-get platform-fee-percentage)) u10000))
      (remaining-amount (- price platform-fee))
      (journalist-share (if (is-some source) (/ (* remaining-amount u7000) u10000) remaining-amount))
      (source-share (if (is-some source) (- remaining-amount journalist-share) u0))
      (access-duration u144) ;; 24 hours in blocks
    )
    (asserts! (get active article) ERR_NOT_FOUND)
    (asserts! (not (has-access tx-sender article-id)) ERR_ALREADY_EXISTS)
    
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    (map-set article-access
      { reader: tx-sender, article-id: article-id }
      { 
        purchased-at: stacks-block-height,
        expires-at: (+ stacks-block-height access-duration)
      }
    )
    
    (map-set articles
      { article-id: article-id }
      (merge article { total-reads: (+ (get total-reads article) u1) })
    )
    
    (let
      (
        (current-journalist-earnings (get-journalist-earnings journalist))
        (new-journalist-earnings {
          total-earned: (+ (get total-earned current-journalist-earnings) journalist-share),
          withdrawable: (+ (get withdrawable current-journalist-earnings) journalist-share)
        })
      )
      (map-set journalist-earnings
        { journalist: journalist }
        new-journalist-earnings
      )
    )
    
    (match source
      source-principal
        (let
          (
            (current-source-earnings (get-source-earnings source-principal))
            (new-source-earnings {
              total-earned: (+ (get total-earned current-source-earnings) source-share),
              withdrawable: (+ (get withdrawable current-source-earnings) source-share)
            })
          )
          (map-set source-earnings
            { source: source-principal }
            new-source-earnings
          )
        )
      true
    )
    
    (ok true)
  )
)

(define-public (withdraw-journalist-earnings)
  (let
    (
      (earnings (get-journalist-earnings tx-sender))
      (withdrawable-amount (get withdrawable earnings))
    )
    (asserts! (> withdrawable-amount u0) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? withdrawable-amount tx-sender tx-sender)))
    
    (begin
      (map-set journalist-earnings
        { journalist: tx-sender }
        {
          total-earned: (get total-earned earnings),
          withdrawable: u0
        }
      )
      (ok withdrawable-amount)
    )
  )
)

(define-public (withdraw-source-earnings)
  (let
    (
      (earnings (get-source-earnings tx-sender))
      (withdrawable-amount (get withdrawable earnings))
    )
    (asserts! (> withdrawable-amount u0) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? withdrawable-amount tx-sender tx-sender)))
    
    (begin
      (map-set source-earnings
        { source: tx-sender }
        {
          total-earned: (get total-earned earnings),
          withdrawable: u0
        }
      )
      (ok withdrawable-amount)
    )
  )
)

(define-public (deactivate-article (article-id uint))
  (let
    (
      (article (unwrap! (get-article article-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get journalist article)) ERR_UNAUTHORIZED)
    
    (map-set articles
      { article-id: article-id }
      (merge article { active: false })
    )
    
    (ok true)
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-fee u2000) ERR_INVALID_AMOUNT)
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)


(define-map bundles
  { bundle-id: uint }
  {
    journalist: principal,
    article-ids: (list 10 uint),
    price: uint,
    created-at: uint,
    active: bool,
    total-purchases: uint
  }
)

(define-map bundle-access
  { reader: principal, bundle-id: uint }
  { purchased-at: uint }
)

(define-data-var next-bundle-id uint u1)

(define-read-only (get-bundle (bundle-id uint))
  (map-get? bundles { bundle-id: bundle-id })
)

(define-read-only (has-bundle-access (reader principal) (bundle-id uint))
  (is-some (map-get? bundle-access { reader: reader, bundle-id: bundle-id }))
)

(define-public (create-bundle (article-ids (list 10 uint)) (bundle-price uint))
  (let
    (
      (bundle-id (var-get next-bundle-id))
    )
    (asserts! (> bundle-price u0) ERR_INVALID_AMOUNT)
    (asserts! (> (len article-ids) u0) ERR_INVALID_AMOUNT)
    (asserts! (fold verify-article-ownership article-ids true) ERR_UNAUTHORIZED)
    
    (map-set bundles
      { bundle-id: bundle-id }
      {
        journalist: tx-sender,
        article-ids: article-ids,
        price: bundle-price,
        created-at: stacks-block-height,
        active: true,
        total-purchases: u0
      }
    )
    (var-set next-bundle-id (+ bundle-id u1))
    (ok bundle-id)
  )
)

(define-public (purchase-bundle (bundle-id uint))
  (let
    (
      (bundle (unwrap! (get-bundle bundle-id) ERR_NOT_FOUND))
      (price (get price bundle))
      (journalist (get journalist bundle))
      (article-ids (get article-ids bundle))
      (platform-fee (/ (* price (var-get platform-fee-percentage)) u10000))
      (journalist-share (- price platform-fee))
    )
    (asserts! (get active bundle) ERR_NOT_FOUND)
    (asserts! (not (has-bundle-access tx-sender bundle-id)) ERR_ALREADY_EXISTS)
    
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    (map-set bundle-access
      { reader: tx-sender, bundle-id: bundle-id }
      { purchased-at: stacks-block-height }
    )
    
    (try! (fold grant-article-access article-ids (ok true)))
    
    (map-set bundles
      { bundle-id: bundle-id }
      (merge bundle { total-purchases: (+ (get total-purchases bundle) u1) })
    )
    
    (map-set journalist-earnings
      { journalist: journalist }
      (let ((earnings (get-journalist-earnings journalist)))
        {
          total-earned: (+ (get total-earned earnings) journalist-share),
          withdrawable: (+ (get withdrawable earnings) journalist-share)
        }
      )
    )
    (ok true)
  )
)

(define-private (verify-article-ownership (article-id uint) (result bool))
  (match (get-article article-id)
    article (and result (is-eq (get journalist article) tx-sender))
    false
  )
)

(define-private (grant-article-access (article-id uint) (result (response bool uint)))
  (match result
    success (ok (map-set article-access
      { reader: tx-sender, article-id: article-id }
      {
        purchased-at: stacks-block-height,
        expires-at: (+ stacks-block-height u144)
      }
    ))
    error result
  )
)


(define-map referral-earnings
  { referrer: principal }
  { total-earned: uint, withdrawable: uint }
)

(define-map article-referrals
  { reader: principal, article-id: uint }
  { referrer: principal }
)

(define-read-only (get-referral-earnings (referrer principal))
  (default-to { total-earned: u0, withdrawable: u0 }
    (map-get? referral-earnings { referrer: referrer })
  )
)

(define-public (purchase-access-with-referral (article-id uint) (referrer principal))
  (let
    (
      (article (unwrap! (get-article article-id) ERR_NOT_FOUND))
      (price (get price article))
      (journalist (get journalist article))
      (source (get source article))
      (platform-fee (/ (* price (var-get platform-fee-percentage)) u10000))
      (remaining-after-platform (- price platform-fee))
      (referral-reward (/ (* remaining-after-platform REFERRAL_REWARD_BPS) u10000))
      (remaining-after-referral (- remaining-after-platform referral-reward))
      (journalist-share (if (is-some source) (/ (* remaining-after-referral u7000) u10000) remaining-after-referral))
      (source-share (if (is-some source) (- remaining-after-referral journalist-share) u0))
      (access-duration u144)
    )
    (asserts! (get active article) ERR_NOT_FOUND)
    (asserts! (not (has-access tx-sender article-id)) ERR_ALREADY_EXISTS)
    (asserts! (not (is-eq tx-sender referrer)) ERR_SELF_REFERRAL)
    
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    (map-set article-access
      { reader: tx-sender, article-id: article-id }
      { purchased-at: stacks-block-height, expires-at: (+ stacks-block-height access-duration) }
    )
    
    (map-set article-referrals
      { reader: tx-sender, article-id: article-id }
      { referrer: referrer }
    )
    
    (map-set articles { article-id: article-id }
      (merge article { total-reads: (+ (get total-reads article) u1) })
    )
    
    (map-set journalist-earnings { journalist: journalist }
      (let ((earnings (get-journalist-earnings journalist)))
        { total-earned: (+ (get total-earned earnings) journalist-share), withdrawable: (+ (get withdrawable earnings) journalist-share) }
      )
    )
    
    (match source source-principal
      (map-set source-earnings { source: source-principal }
        (let ((earnings (get-source-earnings source-principal)))
          { total-earned: (+ (get total-earned earnings) source-share), withdrawable: (+ (get withdrawable earnings) source-share) }
        )
      )
      true
    )
    
    (map-set referral-earnings { referrer: referrer }
      (let ((earnings (get-referral-earnings referrer)))
        { total-earned: (+ (get total-earned earnings) referral-reward), withdrawable: (+ (get withdrawable earnings) referral-reward) }
      )
    )
    (ok true)
  )
)

(define-public (withdraw-referral-earnings)
  (let
    (
      (earnings (get-referral-earnings tx-sender))
      (withdrawable-amount (get withdrawable earnings))
    )
    (asserts! (> withdrawable-amount u0) ERR_INSUFFICIENT_FUNDS)
    (try! (as-contract (stx-transfer? withdrawable-amount tx-sender tx-sender)))
    (map-set referral-earnings { referrer: tx-sender }
      { total-earned: (get total-earned earnings), withdrawable: u0 }
    )
    (ok withdrawable-amount)
  )
)