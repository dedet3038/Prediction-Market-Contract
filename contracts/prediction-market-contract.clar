;; Prediction Market Contract
;; A decentralized prediction market for binary outcomes

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_MARKET_NOT_FOUND (err u101))
(define-constant ERR_MARKET_CLOSED (err u102))
(define-constant ERR_MARKET_NOT_RESOLVED (err u103))
(define-constant ERR_ALREADY_RESOLVED (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_INVALID_OUTCOME (err u106))
(define-constant ERR_NO_POSITION (err u107))
(define-constant ERR_MARKET_STILL_ACTIVE (err u108))
(define-constant ERR_INVALID_AMOUNT (err u109))
(define-constant ERR_MARKET_VALID (err u110))
(define-constant ERR_INVALID_RECIPIENT (err u111))

(define-data-var market-counter uint u0)
(define-data-var contract-fee-rate uint u250)
(define-data-var category-counter uint u0)
(define-data-var liquidity-pool-counter uint u0)

(define-map markets uint {
    creator: principal,
    question: (string-ascii 256),
    category-id: uint,
    end-time: uint,
    resolution-time: uint,
    resolved: bool,
    outcome: (optional bool),
    total-yes-amount: uint,
    total-no-amount: uint,
    fee-collected: uint
})

(define-map categories uint {
    name: (string-ascii 64),
    description: (string-ascii 256),
    creator: principal,
    market-count: uint
})

(define-map category-markets {category-id: uint, market-id: uint} bool)

(define-map positions {market-id: uint, user: principal} {
    yes-amount: uint,
    no-amount: uint
})

(define-map user-claimable {market-id: uint, user: principal} uint)

(define-map liquidity-pools uint {
    market-id: uint,
    creator: principal,
    yes-reserve: uint,
    no-reserve: uint,
    total-shares: uint,
    fee-rate: uint
})

(define-map liquidity-provider-shares {pool-id: uint, provider: principal} uint)

(define-public (create-category (name (string-ascii 64)) (description (string-ascii 256)))
    (let ((category-id (+ (var-get category-counter) u1)))
        (map-set categories category-id {
            name: name,
            description: description,
            creator: tx-sender,
            market-count: u0
        })
        (var-set category-counter category-id)
        (ok category-id)))

(define-public (create-market (question (string-ascii 256)) (category-id uint) (duration uint))
    (let ((market-id (+ (var-get market-counter) u1))
          (end-time (+ burn-block-height duration)))
        (asserts! (is-some (map-get? categories category-id)) ERR_MARKET_NOT_FOUND)
        (map-set markets market-id {
            creator: tx-sender,
            question: question,
            category-id: category-id,
            end-time: end-time,
            resolution-time: (+ end-time u144),
            resolved: false,
            outcome: none,
            total-yes-amount: u0,
            total-no-amount: u0,
            fee-collected: u0
        })
        (map-set category-markets {category-id: category-id, market-id: market-id} true)
        (match (map-get? categories category-id)
            category-data
                (map-set categories category-id 
                    (merge category-data {market-count: (+ (get market-count category-data) u1)}))
            false)
        (var-set market-counter market-id)
        (ok market-id)))

(define-public (place-bet (market-id uint) (outcome bool) (amount uint))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND))
          (current-position (default-to {yes-amount: u0, no-amount: u0} 
                                       (map-get? positions {market-id: market-id, user: tx-sender}))))
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (< burn-block-height (get end-time market-data)) ERR_MARKET_CLOSED)
        (asserts! (not (get resolved market-data)) ERR_ALREADY_RESOLVED)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (if outcome
            (begin
                (map-set positions {market-id: market-id, user: tx-sender} 
                    (merge current-position {yes-amount: (+ (get yes-amount current-position) amount)}))
                (map-set markets market-id 
                    (merge market-data {total-yes-amount: (+ (get total-yes-amount market-data) amount)})))
            (begin
                (map-set positions {market-id: market-id, user: tx-sender} 
                    (merge current-position {no-amount: (+ (get no-amount current-position) amount)}))
                (map-set markets market-id 
                    (merge market-data {total-no-amount: (+ (get total-no-amount market-data) amount)}))))
        (ok true)))

(define-public (resolve-market (market-id uint) (outcome bool))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND)))
        (asserts! (or (is-eq tx-sender (get creator market-data)) 
                      (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        (asserts! (>= burn-block-height (get resolution-time market-data)) ERR_MARKET_STILL_ACTIVE)
        (asserts! (not (get resolved market-data)) ERR_ALREADY_RESOLVED)
        
        (let ((total-pool (+ (get total-yes-amount market-data) (get total-no-amount market-data)))
              (fee-amount (/ (* total-pool (var-get contract-fee-rate)) u10000)))
            (map-set markets market-id 
                (merge market-data {
                    resolved: true, 
                    outcome: (some outcome),
                    fee-collected: fee-amount
                }))
            (try! (as-contract (stx-transfer? fee-amount tx-sender CONTRACT_OWNER)))
            (ok true))))

(define-public (resolve-market-invalid (market-id uint))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND)))
        (asserts! (or (is-eq tx-sender (get creator market-data))
                      (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        (asserts! (>= burn-block-height (get resolution-time market-data)) ERR_MARKET_STILL_ACTIVE)
        (asserts! (not (get resolved market-data)) ERR_ALREADY_RESOLVED)
        (map-set markets market-id (merge market-data {resolved: true, outcome: none, fee-collected: u0}))
        (ok true)))

(define-public (claim-winnings (market-id uint))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND))
          (user-position (unwrap! (map-get? positions {market-id: market-id, user: tx-sender}) ERR_NO_POSITION)))
        (asserts! (get resolved market-data) ERR_MARKET_NOT_RESOLVED)
        
        (let ((winning-outcome (unwrap! (get outcome market-data) ERR_MARKET_NOT_RESOLVED))
              (total-pool (+ (get total-yes-amount market-data) (get total-no-amount market-data)))
              (fee-amount (get fee-collected market-data))
              (prize-pool (- total-pool fee-amount)))
            
            (let ((user-winning-amount (if winning-outcome 
                                         (get yes-amount user-position) 
                                         (get no-amount user-position)))
                  (total-winning-amount (if winning-outcome 
                                          (get total-yes-amount market-data) 
                                          (get total-no-amount market-data))))
                
                (asserts! (> user-winning-amount u0) ERR_NO_POSITION)
                
                (let ((user-payout (if (> total-winning-amount u0)
                                     (/ (* user-winning-amount prize-pool) total-winning-amount)
                                     u0)))
                    (map-delete positions {market-id: market-id, user: tx-sender})
                    (try! (as-contract (stx-transfer? user-payout tx-sender tx-sender)))
                    (ok user-payout))))))

(define-public (claim-refund (market-id uint))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND))
          (user-position (unwrap! (map-get? positions {market-id: market-id, user: tx-sender}) ERR_NO_POSITION)))
        (asserts! (get resolved market-data) ERR_MARKET_NOT_RESOLVED)
        (asserts! (is-none (get outcome market-data)) ERR_MARKET_VALID)
        (let ((refund-amount (+ (get yes-amount user-position) (get no-amount user-position))))
            (map-delete positions {market-id: market-id, user: tx-sender})
            (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
            (ok refund-amount))))

(define-public (emergency-withdraw (market-id uint))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND))
          (user-position (unwrap! (map-get? positions {market-id: market-id, user: tx-sender}) ERR_NO_POSITION)))
        (asserts! (not (get resolved market-data)) ERR_ALREADY_RESOLVED)
        (asserts! (> burn-block-height (+ (get resolution-time market-data) u1008)) ERR_MARKET_STILL_ACTIVE)
        
        (let ((total-amount (+ (get yes-amount user-position) (get no-amount user-position))))
            (map-delete positions {market-id: market-id, user: tx-sender})
            (try! (as-contract (stx-transfer? total-amount tx-sender tx-sender)))
            (ok total-amount))))

(define-public (set-fee-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-rate u1000) ERR_INVALID_AMOUNT)
        (var-set contract-fee-rate new-rate)
        (ok true)))

(define-public (create-liquidity-pool (market-id uint) (initial-yes-amount uint) (initial-no-amount uint) (pool-fee-rate uint))
    (let ((pool-id (+ (var-get liquidity-pool-counter) u1))
          (market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND)))
        (asserts! (> initial-yes-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> initial-no-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= pool-fee-rate u1000) ERR_INVALID_AMOUNT)
        (asserts! (< burn-block-height (get end-time market-data)) ERR_MARKET_CLOSED)

        (let ((total-shares (+ initial-yes-amount initial-no-amount)))
            (try! (stx-transfer? (+ initial-yes-amount initial-no-amount) tx-sender (as-contract tx-sender)))
            (map-set liquidity-pools pool-id {
                market-id: market-id,
                creator: tx-sender,
                yes-reserve: initial-yes-amount,
                no-reserve: initial-no-amount,
                total-shares: total-shares,
                fee-rate: pool-fee-rate
            })
            (map-set liquidity-provider-shares {pool-id: pool-id, provider: tx-sender} total-shares)
            (var-set liquidity-pool-counter pool-id)
            (ok pool-id))))

(define-public (add-liquidity (pool-id uint) (yes-amount uint) (no-amount uint))
    (let ((pool-data (unwrap! (map-get? liquidity-pools pool-id) ERR_MARKET_NOT_FOUND))
          (provider-shares (default-to u0 (map-get? liquidity-provider-shares {pool-id: pool-id, provider: tx-sender}))))
        (asserts! (> yes-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> no-amount u0) ERR_INVALID_AMOUNT)

        (let ((current-yes-reserve (get yes-reserve pool-data))
              (current-no-reserve (get no-reserve pool-data))
              (current-total-shares (get total-shares pool-data))
              (new-shares (/ (* (+ yes-amount no-amount) current-total-shares) (+ current-yes-reserve current-no-reserve))))
            (try! (stx-transfer? (+ yes-amount no-amount) tx-sender (as-contract tx-sender)))
            (map-set liquidity-pools pool-id (merge pool-data {
                yes-reserve: (+ current-yes-reserve yes-amount),
                no-reserve: (+ current-no-reserve no-amount),
                total-shares: (+ current-total-shares new-shares)
            }))
            (map-set liquidity-provider-shares {pool-id: pool-id, provider: tx-sender} (+ provider-shares new-shares))
            (ok new-shares))))

(define-public (remove-liquidity (pool-id uint) (shares-to-remove uint))
    (let ((pool-data (unwrap! (map-get? liquidity-pools pool-id) ERR_MARKET_NOT_FOUND))
          (provider-shares (unwrap! (map-get? liquidity-provider-shares {pool-id: pool-id, provider: tx-sender}) ERR_NO_POSITION)))
        (asserts! (> shares-to-remove u0) ERR_INVALID_AMOUNT)
        (asserts! (<= shares-to-remove provider-shares) ERR_INSUFFICIENT_FUNDS)

        (let ((current-yes-reserve (get yes-reserve pool-data))
              (current-no-reserve (get no-reserve pool-data))
              (current-total-shares (get total-shares pool-data))
              (yes-amount-out (/ (* shares-to-remove current-yes-reserve) current-total-shares))
              (no-amount-out (/ (* shares-to-remove current-no-reserve) current-total-shares)))
            (map-set liquidity-pools pool-id (merge pool-data {
                yes-reserve: (- current-yes-reserve yes-amount-out),
                no-reserve: (- current-no-reserve no-amount-out),
                total-shares: (- current-total-shares shares-to-remove)
            }))
            (map-set liquidity-provider-shares {pool-id: pool-id, provider: tx-sender} (- provider-shares shares-to-remove))
            (try! (as-contract (stx-transfer? (+ yes-amount-out no-amount-out) tx-sender tx-sender)))
            (ok (+ yes-amount-out no-amount-out)))))

(define-public (swap-in-pool (pool-id uint) (input-outcome bool) (input-amount uint) (min-output uint))
    (let ((pool-data (unwrap! (map-get? liquidity-pools pool-id) ERR_MARKET_NOT_FOUND)))
        (asserts! (> input-amount u0) ERR_INVALID_AMOUNT)

        (let ((current-yes-reserve (get yes-reserve pool-data))
              (current-no-reserve (get no-reserve pool-data))
              (pool-fee-rate (get fee-rate pool-data))
              (fee-amount (/ (* input-amount pool-fee-rate) u10000))
              (input-after-fee (- input-amount fee-amount)))

            (let ((output-amount (if input-outcome
                                    (/ (* input-after-fee current-no-reserve) (+ current-yes-reserve input-after-fee))
                                    (/ (* input-after-fee current-yes-reserve) (+ current-no-reserve input-after-fee)))))
                (asserts! (>= output-amount min-output) ERR_INSUFFICIENT_FUNDS)

                (try! (stx-transfer? input-amount tx-sender (as-contract tx-sender)))

                (if input-outcome
                    (map-set liquidity-pools pool-id (merge pool-data {
                        yes-reserve: (+ current-yes-reserve input-after-fee),
                        no-reserve: (- current-no-reserve output-amount)
                    }))
                    (map-set liquidity-pools pool-id (merge pool-data {
                        no-reserve: (+ current-no-reserve input-after-fee),
                        yes-reserve: (- current-yes-reserve output-amount)
                    })))

                (try! (as-contract (stx-transfer? output-amount tx-sender tx-sender)))
                (ok output-amount)))))

(define-read-only (get-liquidity-pool (pool-id uint))
    (map-get? liquidity-pools pool-id))

(define-read-only (get-provider-shares (pool-id uint) (provider principal))
    (ok (default-to u0 (map-get? liquidity-provider-shares {pool-id: pool-id, provider: provider}))))

(define-read-only (get-pool-price (pool-id uint))
    (match (map-get? liquidity-pools pool-id)
        pool-data
            (let ((yes-reserve (get yes-reserve pool-data))
                  (no-reserve (get no-reserve pool-data)))
                (if (> no-reserve u0)
                    (ok (/ (* yes-reserve u10000) (+ yes-reserve no-reserve)))
                    (ok u5000)))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-swap-output (pool-id uint) (input-outcome bool) (input-amount uint))
    (match (map-get? liquidity-pools pool-id)
        pool-data
            (let ((yes-reserve (get yes-reserve pool-data))
                  (no-reserve (get no-reserve pool-data))
                  (pool-fee-rate (get fee-rate pool-data))
                  (fee-amount (/ (* input-amount pool-fee-rate) u10000))
                  (input-after-fee (- input-amount fee-amount)))
                (if input-outcome
                    (ok (/ (* input-after-fee no-reserve) (+ yes-reserve input-after-fee)))
                    (ok (/ (* input-after-fee yes-reserve) (+ no-reserve input-after-fee)))))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-market (market-id uint))
    (map-get? markets market-id))

(define-read-only (get-user-position (market-id uint) (user principal))
    (map-get? positions {market-id: market-id, user: user}))

(define-read-only (get-market-odds (market-id uint))
    (match (map-get? markets market-id)
        market-data 
            (let ((total-yes (get total-yes-amount market-data))
                  (total-no (get total-no-amount market-data))
                  (total-pool (+ total-yes total-no)))
                (if (> total-pool u0)
                    (ok {
                        yes-odds: (/ (* total-yes u10000) total-pool),
                        no-odds: (/ (* total-no u10000) total-pool),
                        total-pool: total-pool
                    })
                    (ok {yes-odds: u5000, no-odds: u5000, total-pool: u0})))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-potential-payout (market-id uint) (outcome bool) (bet-amount uint))
    (match (map-get? markets market-id)
        market-data
            (let ((total-yes (get total-yes-amount market-data))
                  (total-no (get total-no-amount market-data))
                  (total-pool (+ total-yes total-no))
                  (fee-rate (var-get contract-fee-rate))
                  (new-total-pool (+ total-pool bet-amount))
                  (prize-pool (- new-total-pool (/ (* new-total-pool fee-rate) u10000))))
                
                (if outcome
                    (let ((new-yes-total (+ total-yes bet-amount)))
                        (if (> new-yes-total u0)
                            (ok (/ (* bet-amount prize-pool) new-yes-total))
                            (ok u0)))
                    (let ((new-no-total (+ total-no bet-amount)))
                        (if (> new-no-total u0)
                            (ok (/ (* bet-amount prize-pool) new-no-total))
                            (ok u0)))))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-user-claimable-amount (market-id uint) (user principal))
    (match (map-get? markets market-id)
        market-data
            (if (get resolved market-data)
                (match (get outcome market-data)
                    winning-outcome
                        (match (map-get? positions {market-id: market-id, user: user})
                            user-position
                                (let ((total-pool (+ (get total-yes-amount market-data) (get total-no-amount market-data)))
                                      (prize-pool (- total-pool (get fee-collected market-data)))
                                      (user-winning-amount (if winning-outcome 
                                                             (get yes-amount user-position) 
                                                             (get no-amount user-position)))
                                      (total-winning-amount (if winning-outcome 
                                                              (get total-yes-amount market-data) 
                                                              (get total-no-amount market-data))))
                                    (if (and (> user-winning-amount u0) (> total-winning-amount u0))
                                        (ok (/ (* user-winning-amount prize-pool) total-winning-amount))
                                        (ok u0)))
                            (ok u0))
                    (ok u0))
                (ok u0))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-contract-stats)
    (ok {
        total-markets: (var-get market-counter),
        fee-rate: (var-get contract-fee-rate),
        contract-owner: CONTRACT_OWNER
    }))

(define-read-only (get-market-list (start uint) (limit uint))
    (let ((max-id (var-get market-counter))
          (target-end (+ start limit))
          (end-id (if (<= target-end max-id) target-end max-id)))
        (ok (map get-market-info (list start (+ start u1) (+ start u2) (+ start u3) (+ start u4) 
                                              (+ start u5) (+ start u6) (+ start u7) (+ start u8) (+ start u9))))))

(define-private (get-market-info (market-id uint))
    (map-get? markets market-id))

(define-read-only (is-market-active (market-id uint))
    (match (map-get? markets market-id)
        market-data
            (ok (and (< burn-block-height (get end-time market-data))
                     (not (get resolved market-data))))
        ERR_MARKET_NOT_FOUND))

(define-read-only (can-resolve-market (market-id uint) (caller principal))
    (match (map-get? markets market-id)
        market-data
            (ok (and (>= burn-block-height (get resolution-time market-data))
                     (not (get resolved market-data))
                     (or (is-eq caller (get creator market-data))
                         (is-eq caller CONTRACT_OWNER))))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-time-until-resolution (market-id uint))
    (match (map-get? markets market-id)
        market-data
            (if (>= burn-block-height (get resolution-time market-data))
                (ok u0)
                (ok (- (get resolution-time market-data) burn-block-height)))
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-category (category-id uint))
    (map-get? categories category-id))

(define-read-only (get-all-categories)
    (let ((category-count (var-get category-counter)))
        (ok (map get-category-info (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)))))

(define-private (get-category-info (category-id uint))
    (if (<= category-id (var-get category-counter))
        (map-get? categories category-id)
        none))

(define-read-only (get-markets-by-category (category-id uint) (limit uint))
    (ok (list 
        (get-market-in-category category-id u1)
        (get-market-in-category category-id u2)
        (get-market-in-category category-id u3)
        (get-market-in-category category-id u4)
        (get-market-in-category category-id u5))))

(define-private (get-market-in-category (target-category uint) (market-id uint))
    (if (<= market-id (var-get market-counter))
        (match (map-get? markets market-id)
            market-data
                (if (is-eq (get category-id market-data) target-category)
                    (some market-data)
                    none)
            none)
        none))

(define-read-only (get-category-stats (category-id uint))
    (match (map-get? categories category-id)
        category-data
            (ok {
                name: (get name category-data),
                description: (get description category-data),
                market-count: (get market-count category-data),
                creator: (get creator category-data)
            })
        ERR_MARKET_NOT_FOUND))

(define-read-only (get-total-categories)
    (ok (var-get category-counter)))

(define-public (batch-place-bet (bets (list 10 {market-id: uint, outcome: bool, amount: uint})))
    (fold batch-place-bet-iter bets (ok true)))

(define-private (batch-place-bet-iter (bet {market-id: uint, outcome: bool, amount: uint}) (previous-result (response bool uint)))
    (match previous-result
        prev-ok
            (place-bet (get market-id bet) (get outcome bet) (get amount bet))
        prev-err
            previous-result))

(define-public (transfer-position (market-id uint) (recipient principal) (outcome bool) (amount uint))
    (let ((market-data (unwrap! (map-get? markets market-id) ERR_MARKET_NOT_FOUND))
          (sender-position (unwrap! (map-get? positions {market-id: market-id, user: tx-sender}) ERR_NO_POSITION))
          (recipient-position (default-to {yes-amount: u0, no-amount: u0} 
                                        (map-get? positions {market-id: market-id, user: recipient}))))
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (not (is-eq tx-sender recipient)) ERR_INVALID_RECIPIENT)
        
        (if outcome
            (begin
                (asserts! (>= (get yes-amount sender-position) amount) ERR_INSUFFICIENT_FUNDS)
                (map-set positions {market-id: market-id, user: tx-sender}
                    (merge sender-position {yes-amount: (- (get yes-amount sender-position) amount)}))
                (map-set positions {market-id: market-id, user: recipient}
                    (merge recipient-position {yes-amount: (+ (get yes-amount recipient-position) amount)})))
            (begin
                (asserts! (>= (get no-amount sender-position) amount) ERR_INSUFFICIENT_FUNDS)
                (map-set positions {market-id: market-id, user: tx-sender}
                    (merge sender-position {no-amount: (- (get no-amount sender-position) amount)}))
                (map-set positions {market-id: market-id, user: recipient}
                    (merge recipient-position {no-amount: (+ (get no-amount recipient-position) amount)}))))
        (ok true)))

(define-public (batch-claim-winnings (market-ids (list 10 uint)))
    (fold batch-claim-winnings-iter market-ids (ok u0)))

(define-private (batch-claim-winnings-iter (market-id uint) (previous-result (response uint uint)))
    (match previous-result
        total-claimed
            (match (claim-winnings market-id)
                claimed-amount (ok (+ total-claimed claimed-amount))
                err-code (err err-code))
        prev-err
            previous-result))
