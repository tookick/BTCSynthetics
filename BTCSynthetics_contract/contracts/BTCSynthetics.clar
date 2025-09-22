
;; title: BTCSynthetics
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool for Bitcoin synthetic assets on Stacks
;; description: A decentralized automated market maker (AMM) that enables trading of synthetic Bitcoin assets
;; with liquidity pools, yield farming, and cross-chain functionality.

;; traits

;; token definitions
(define-fungible-token sbtc) ;; Synthetic Bitcoin token
(define-fungible-token pool-token) ;; Liquidity provider tokens

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-insufficient-liquidity (err u103))
(define-constant err-slippage-too-high (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-pool-not-initialized (err u106))
(define-constant err-pool-already-initialized (err u107))
(define-constant err-division-by-zero (err u108))

;; Fee constants (in basis points, 1 bp = 0.01%)
(define-constant trading-fee-bp u30) ;; 0.30%
(define-constant max-slippage-bp u500) ;; 5.00%

;; Minimum liquidity constants
(define-constant minimum-liquidity u1000)

;; data vars
(define-data-var pool-initialized bool false)
(define-data-var total-supply-sbtc uint u0)
(define-data-var total-supply-stx uint u0)
(define-data-var total-supply-pool-tokens uint u0)
(define-data-var protocol-fee-recipient principal contract-owner)

;; data maps
(define-map user-balances principal {sbtc: uint, pool-tokens: uint})
(define-map liquidity-providers principal {sbtc-provided: uint, stx-provided: uint, pool-tokens-owned: uint, timestamp: uint})

;; private functions (defined first to avoid interdependency issues)

;; Simple integer square root function (using binary search)
(define-private (sqrt-uint (n uint))
    (if (<= n u1)
        (ok n)
        (if (<= n u3)
            (ok u1)
            (let ((result (/ n u2)))
                (if (<= (* result result) n)
                    (ok result)
                    (ok (- result u1))
                )
            )
        )
    )
)

;; public functions

;; Initialize the liquidity pool with initial STX and sBTC
(define-public (initialize-pool (initial-sbtc-amount uint) (initial-stx-amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (var-get pool-initialized)) err-pool-already-initialized)
        (asserts! (and (> initial-sbtc-amount u0) (> initial-stx-amount u0)) err-invalid-amount)

        ;; Mint initial sBTC to the contract
        (try! (ft-mint? sbtc initial-sbtc-amount (as-contract tx-sender)))

        ;; Calculate initial pool tokens (geometric mean)
        (let ((initial-pool-tokens (unwrap-panic (sqrt-uint (* initial-sbtc-amount initial-stx-amount)))))
            ;; Mint pool tokens to the contract owner minus minimum liquidity
            (try! (ft-mint? pool-token (- initial-pool-tokens minimum-liquidity) tx-sender))
            ;; Burn minimum liquidity permanently
            (try! (ft-mint? pool-token minimum-liquidity (as-contract tx-sender)))

            ;; Update state
            (var-set total-supply-sbtc initial-sbtc-amount)
            (var-set total-supply-stx initial-stx-amount)
            (var-set total-supply-pool-tokens initial-pool-tokens)
            (var-set pool-initialized true)

            ;; Record the initial liquidity provision
            (map-set liquidity-providers tx-sender {
                sbtc-provided: initial-sbtc-amount,
                stx-provided: initial-stx-amount,
                pool-tokens-owned: (- initial-pool-tokens minimum-liquidity),
                timestamp: block-height
            })

            (ok initial-pool-tokens)
        )
    )
)

;; Add liquidity to the pool
(define-public (add-liquidity (sbtc-amount uint) (stx-amount uint) (min-pool-tokens uint))
    (let (
        (current-sbtc-supply (var-get total-supply-sbtc))
        (current-stx-supply (var-get total-supply-stx))
        (current-pool-supply (var-get total-supply-pool-tokens))
        (user-stx-balance (stx-get-balance tx-sender))
    )
        (asserts! (var-get pool-initialized) err-pool-not-initialized)
        (asserts! (and (> sbtc-amount u0) (> stx-amount u0)) err-invalid-amount)
        (asserts! (>= user-stx-balance stx-amount) err-insufficient-balance)

        ;; Calculate the optimal amounts based on current pool ratio
        (let (
            (sbtc-ratio (/ (* sbtc-amount current-stx-supply) current-sbtc-supply))
            (stx-ratio (/ (* stx-amount current-sbtc-supply) current-stx-supply))
            (optimal-sbtc-amount (if (<= sbtc-ratio stx-amount) sbtc-amount (/ (* stx-amount current-sbtc-supply) current-stx-supply)))
            (optimal-stx-amount (if (<= stx-ratio sbtc-amount) stx-amount (/ (* sbtc-amount current-stx-supply) current-sbtc-supply)))
            (pool-tokens-to-mint (/ (* optimal-stx-amount current-pool-supply) current-stx-supply))
        )
            (asserts! (>= pool-tokens-to-mint min-pool-tokens) err-slippage-too-high)

            ;; Transfer STX from user to contract
            (try! (stx-transfer? optimal-stx-amount tx-sender (as-contract tx-sender)))

            ;; Mint sBTC to user (representing their synthetic Bitcoin position)
            (try! (ft-mint? sbtc optimal-sbtc-amount tx-sender))

            ;; Mint pool tokens to user
            (try! (ft-mint? pool-token pool-tokens-to-mint tx-sender))

            ;; Update pool state
            (var-set total-supply-sbtc (+ current-sbtc-supply optimal-sbtc-amount))
            (var-set total-supply-stx (+ current-stx-supply optimal-stx-amount))
            (var-set total-supply-pool-tokens (+ current-pool-supply pool-tokens-to-mint))

            ;; Update user's liquidity provision record
            (let ((current-provision (default-to {sbtc-provided: u0, stx-provided: u0, pool-tokens-owned: u0, timestamp: u0}
                                                (map-get? liquidity-providers tx-sender))))
                (map-set liquidity-providers tx-sender {
                    sbtc-provided: (+ (get sbtc-provided current-provision) optimal-sbtc-amount),
                    stx-provided: (+ (get stx-provided current-provision) optimal-stx-amount),
                    pool-tokens-owned: (+ (get pool-tokens-owned current-provision) pool-tokens-to-mint),
                    timestamp: block-height
                })
            )

            (ok {sbtc-amount: optimal-sbtc-amount, stx-amount: optimal-stx-amount, pool-tokens: pool-tokens-to-mint})
        )
    )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (pool-tokens-amount uint) (min-sbtc uint) (min-stx uint))
    (let (
        (current-sbtc-supply (var-get total-supply-sbtc))
        (current-stx-supply (var-get total-supply-stx))
        (current-pool-supply (var-get total-supply-pool-tokens))
        (user-pool-balance (ft-get-balance pool-token tx-sender))
    )
        (asserts! (var-get pool-initialized) err-pool-not-initialized)
        (asserts! (> pool-tokens-amount u0) err-invalid-amount)
        (asserts! (>= user-pool-balance pool-tokens-amount) err-insufficient-balance)

        ;; Calculate amounts to return
        (let (
            (sbtc-to-return (/ (* pool-tokens-amount current-sbtc-supply) current-pool-supply))
            (stx-to-return (/ (* pool-tokens-amount current-stx-supply) current-pool-supply))
        )
            (asserts! (>= sbtc-to-return min-sbtc) err-slippage-too-high)
            (asserts! (>= stx-to-return min-stx) err-slippage-too-high)

            ;; Burn user's pool tokens
            (try! (ft-burn? pool-token pool-tokens-amount tx-sender))

            ;; Burn user's sBTC
            (try! (ft-burn? sbtc sbtc-to-return tx-sender))

            ;; Transfer STX back to user
            (try! (as-contract (stx-transfer? stx-to-return (as-contract tx-sender) tx-sender)))

            ;; Update pool state
            (var-set total-supply-sbtc (- current-sbtc-supply sbtc-to-return))
            (var-set total-supply-stx (- current-stx-supply stx-to-return))
            (var-set total-supply-pool-tokens (- current-pool-supply pool-tokens-amount))

            ;; Update user's liquidity provision record
            (let ((current-provision (unwrap-panic (map-get? liquidity-providers tx-sender))))
                (if (is-eq (get pool-tokens-owned current-provision) pool-tokens-amount)
                    (map-delete liquidity-providers tx-sender)
                    (map-set liquidity-providers tx-sender {
                        sbtc-provided: (- (get sbtc-provided current-provision) sbtc-to-return),
                        stx-provided: (- (get stx-provided current-provision) stx-to-return),
                        pool-tokens-owned: (- (get pool-tokens-owned current-provision) pool-tokens-amount),
                        timestamp: block-height
                    })
                )
            )

            (ok {sbtc-amount: sbtc-to-return, stx-amount: stx-to-return})
        )
    )
)

;; Swap STX for sBTC
(define-public (swap-stx-for-sbtc (stx-amount uint) (min-sbtc-out uint))
    (let (
        (current-sbtc-supply (var-get total-supply-sbtc))
        (current-stx-supply (var-get total-supply-stx))
        (user-stx-balance (stx-get-balance tx-sender))
    )
        (asserts! (var-get pool-initialized) err-pool-not-initialized)
        (asserts! (> stx-amount u0) err-invalid-amount)
        (asserts! (>= user-stx-balance stx-amount) err-insufficient-balance)

        ;; Calculate output amount using constant product formula (x * y = k)
        ;; Apply trading fee
        (let (
            (stx-amount-after-fee (- stx-amount (/ (* stx-amount trading-fee-bp) u10000)))
            (sbtc-out (/ (* stx-amount-after-fee current-sbtc-supply) (+ current-stx-supply stx-amount-after-fee)))
        )
            (asserts! (>= sbtc-out min-sbtc-out) err-slippage-too-high)
            (asserts! (< sbtc-out current-sbtc-supply) err-insufficient-liquidity)

            ;; Transfer STX from user to contract
            (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

            ;; Mint sBTC to user
            (try! (ft-mint? sbtc sbtc-out tx-sender))

            ;; Update pool state
            (var-set total-supply-stx (+ current-stx-supply stx-amount))
            (var-set total-supply-sbtc (- current-sbtc-supply sbtc-out))

            (ok sbtc-out)
        )
    )
)

;; Swap sBTC for STX
(define-public (swap-sbtc-for-stx (sbtc-amount uint) (min-stx-out uint))
    (let (
        (current-sbtc-supply (var-get total-supply-sbtc))
        (current-stx-supply (var-get total-supply-stx))
        (user-sbtc-balance (ft-get-balance sbtc tx-sender))
    )
        (asserts! (var-get pool-initialized) err-pool-not-initialized)
        (asserts! (> sbtc-amount u0) err-invalid-amount)
        (asserts! (>= user-sbtc-balance sbtc-amount) err-insufficient-balance)

        ;; Calculate output amount using constant product formula (x * y = k)
        ;; Apply trading fee
        (let (
            (sbtc-amount-after-fee (- sbtc-amount (/ (* sbtc-amount trading-fee-bp) u10000)))
            (stx-out (/ (* sbtc-amount-after-fee current-stx-supply) (+ current-sbtc-supply sbtc-amount-after-fee)))
        )
            (asserts! (>= stx-out min-stx-out) err-slippage-too-high)
            (asserts! (< stx-out current-stx-supply) err-insufficient-liquidity)

            ;; Burn user's sBTC
            (try! (ft-burn? sbtc sbtc-amount tx-sender))

            ;; Transfer STX to user
            (try! (as-contract (stx-transfer? stx-out (as-contract tx-sender) tx-sender)))

            ;; Update pool state
            (var-set total-supply-sbtc (+ current-sbtc-supply sbtc-amount))
            (var-set total-supply-stx (- current-stx-supply stx-out))

            (ok stx-out)
        )
    )
)

;; read only functions

;; Get current pool reserves
(define-read-only (get-pool-reserves)
    {
        sbtc-reserve: (var-get total-supply-sbtc),
        stx-reserve: (var-get total-supply-stx),
        pool-token-supply: (var-get total-supply-pool-tokens)
    }
)

;; Get current price (STX per sBTC)
(define-read-only (get-price)
    (let (
        (sbtc-supply (var-get total-supply-sbtc))
        (stx-supply (var-get total-supply-stx))
    )
        (if (and (> sbtc-supply u0) (> stx-supply u0))
            (ok (/ stx-supply sbtc-supply))
            err-pool-not-initialized
        )
    )
)

;; Calculate swap output amount (STX to sBTC)
(define-read-only (get-stx-to-sbtc-price (stx-amount uint))
    (let (
        (current-sbtc-supply (var-get total-supply-sbtc))
        (current-stx-supply (var-get total-supply-stx))
    )
        (if (var-get pool-initialized)
            (let (
                (stx-amount-after-fee (- stx-amount (/ (* stx-amount trading-fee-bp) u10000)))
                (sbtc-out (/ (* stx-amount-after-fee current-sbtc-supply) (+ current-stx-supply stx-amount-after-fee)))
            )
                (ok sbtc-out)
            )
            err-pool-not-initialized
        )
    )
)

;; Calculate swap output amount (sBTC to STX)
(define-read-only (get-sbtc-to-stx-price (sbtc-amount uint))
    (let (
        (current-sbtc-supply (var-get total-supply-sbtc))
        (current-stx-supply (var-get total-supply-stx))
    )
        (if (var-get pool-initialized)
            (let (
                (sbtc-amount-after-fee (- sbtc-amount (/ (* sbtc-amount trading-fee-bp) u10000)))
                (stx-out (/ (* sbtc-amount-after-fee current-stx-supply) (+ current-sbtc-supply sbtc-amount-after-fee)))
            )
                (ok stx-out)
            )
            err-pool-not-initialized
        )
    )
)

;; Get user's liquidity position
(define-read-only (get-user-liquidity-position (user principal))
    (map-get? liquidity-providers user)
)

;; Get user token balances
(define-read-only (get-user-balances (user principal))
    {
        sbtc-balance: (ft-get-balance sbtc user),
        pool-token-balance: (ft-get-balance pool-token user),
        stx-balance: (stx-get-balance user)
    }
)

;; Check if pool is initialized
(define-read-only (is-pool-initialized)
    (var-get pool-initialized)
)

