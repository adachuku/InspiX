;; InspiX - A Creative Asset Bonding Protocol for Stacks Blockchain
;; This contract provides secure asset bonding functionality with creator-focused features

;; Define constants
(define-constant FORGE-MASTER tx-sender)
(define-constant ERR-PERMISSION-DENIED (err u300))
(define-constant ERR-BOND-EXISTS (err u301))
(define-constant ERR-NO-ACTIVE-BOND (err u302))
(define-constant ERR-INVALID-BOND-SIZE (err u303))
(define-constant ERR-BALANCE-TOO-LOW (err u304))
(define-constant ERR-FORGE-OFFLINE (err u305))
(define-constant ERR-INVALID-EPOCHS (err u306))
(define-constant ERR-FORGE-CAPACITY-EXCEEDED (err u307))
(define-constant ERR-CREATION-FREEZE (err u308))

;; Minimum and maximum bonding amounts (in microSTX)
(define-constant MIN-BOND-SIZE u500000) ;; 0.5 STX
(define-constant MAX-BOND-SIZE u200000000000000) ;; 200M STX
(define-constant MIN-CREATION-EPOCHS u2)
(define-constant MAX-CREATION-EPOCHS u20)
(define-constant CREATION-FREEZE-DURATION u432) ;; blocks (~72 hours)

;; Data variables
(define-data-var forge-active bool true)
(define-data-var total-bonded-assets uint u0)
(define-data-var forge-capacity uint u1000000000000000) ;; 1B STX forge capacity
(define-data-var inspiration-multiplier uint u110) ;; 1.10x base inspiration

;; Data maps
(define-map creator-bonds principal {
    bonded-amount: uint,
    creation-epochs: uint,
    bond-initiation-block: uint,
    creation-completion-block: uint,
    inspiration-collected: uint,
    last-collection-block: uint
})

(define-map creation-freeze-periods principal uint)

(define-map verified-creators principal bool)

;; Read-only functions

;; Get creator bond information
(define-read-only (get-creator-bond (artist principal))
    (map-get? creator-bonds artist)
)

;; Get total bonded assets in the forge
(define-read-only (get-total-bonded-assets)
    (var-get total-bonded-assets)
)

;; Check if forge is currently active
(define-read-only (is-forge-active)
    (var-get forge-active)
)

;; Get available forge capacity
(define-read-only (get-forge-availability)
    (- (var-get forge-capacity) (var-get total-bonded-assets))
)

;; Calculate potential inspiration for a creator
(define-read-only (calculate-inspiration-rewards (artist principal))
    (match (map-get? creator-bonds artist)
        bond-data 
        (let (
            (bonded-amount (get bonded-amount bond-data))
            (creation-epochs (get creation-epochs bond-data))
            (blocks-since-collection (- stacks-block-height (get last-collection-block bond-data)))
            (inspiration-rate (/ (* bonded-amount (var-get inspiration-multiplier)) u10000))
        )
            (some (* inspiration-rate blocks-since-collection))
        )
        none
    )
)

;; Check if creator is in freeze period
(define-read-only (is-in-creation-freeze (artist principal))
    (match (map-get? creation-freeze-periods artist)
        freeze-block
        (< stacks-block-height (+ freeze-block CREATION-FREEZE-DURATION))
        false
    )
)

;; Get remaining freeze period blocks
(define-read-only (get-freeze-remaining (artist principal))
    (match (map-get? creation-freeze-periods artist)
        freeze-block
        (let ((remaining (- (+ freeze-block CREATION-FREEZE-DURATION) stacks-block-height)))
            (if (> remaining u0) (some remaining) none)
        )
        none
    )
)

;; Private functions

;; Validate bonding parameters
(define-private (validate-bond-parameters (amount uint) (epochs uint))
    (and 
        (>= amount MIN-BOND-SIZE)
        (<= amount MAX-BOND-SIZE)
        (>= epochs MIN-CREATION-EPOCHS)
        (<= epochs MAX-CREATION-EPOCHS)
    )
)

;; Check if forge has available capacity
(define-private (has-forge-capacity (amount uint))
    (>= (get-forge-availability) amount)
)

;; Public functions

;; Initiate creator bonding
(define-public (initiate-bond (amount uint) (epochs uint))
    (let (
        (artist tx-sender)
        (current-balance (stx-get-balance artist))
    )
        ;; Validate conditions
        (asserts! (var-get forge-active) ERR-FORGE-OFFLINE)
        (asserts! (not (is-in-creation-freeze artist)) ERR-CREATION-FREEZE)
        (asserts! (validate-bond-parameters amount epochs) ERR-INVALID-EPOCHS)
        (asserts! (>= current-balance amount) ERR-BALANCE-TOO-LOW)
        (asserts! (has-forge-capacity amount) ERR-FORGE-CAPACITY-EXCEEDED)
        (asserts! (is-none (map-get? creator-bonds artist)) ERR-BOND-EXISTS)
        
        ;; Transfer tokens to contract
        (try! (stx-transfer? amount artist (as-contract tx-sender)))
        
        ;; Calculate creation completion block
        (let ((completion-block (+ stacks-block-height (* epochs u2016)))) ;; ~2016 blocks per epoch
            ;; Store creator bond data
            (map-set creator-bonds artist {
                bonded-amount: amount,
                creation-epochs: epochs,
                bond-initiation-block: stacks-block-height,
                creation-completion-block: completion-block,
                inspiration-collected: u0,
                last-collection-block: stacks-block-height
            })
            
            ;; Update total bonded assets
            (var-set total-bonded-assets (+ (var-get total-bonded-assets) amount))
            
            (ok true)
        )
    )
)

;; Collect inspiration rewards
(define-public (collect-inspiration)
    (let (
        (artist tx-sender)
        (bond-data (unwrap! (map-get? creator-bonds artist) ERR-NO-ACTIVE-BOND))
        (pending-inspiration (unwrap! (calculate-inspiration-rewards artist) ERR-NO-ACTIVE-BOND))
    )
        ;; Ensure there is inspiration to collect
        (asserts! (> pending-inspiration u0) ERR-INVALID-BOND-SIZE)
        
        ;; Update bond's last collection block
        (map-set creator-bonds artist 
            (merge bond-data {
                last-collection-block: stacks-block-height,
                inspiration-collected: (+ (get inspiration-collected bond-data) pending-inspiration)
            })
        )
        
        ;; Transfer inspiration rewards
        (as-contract (stx-transfer? pending-inspiration tx-sender artist))
    )
)

;; Complete creation and release bond
(define-public (complete-creation)
    (let (
        (artist tx-sender)
        (bond-data (unwrap! (map-get? creator-bonds artist) ERR-NO-ACTIVE-BOND))
        (bonded-amount (get bonded-amount bond-data))
        (completion-block (get creation-completion-block bond-data))
    )
        ;; Ensure creation period has ended
        (asserts! (>= stacks-block-height completion-block) ERR-INVALID-BOND-SIZE)
        
        ;; Collect any pending inspiration first
        (try! (collect-inspiration))
        
        ;; Remove bond data
        (map-delete creator-bonds artist)
        
        ;; Set creation freeze period
        (map-set creation-freeze-periods artist stacks-block-height)
        
        ;; Update total bonded assets
        (var-set total-bonded-assets (- (var-get total-bonded-assets) bonded-amount))
        
        ;; Return bonded assets
        (as-contract (stx-transfer? bonded-amount tx-sender artist))
    )
)

;; Abandon creation with penalty
(define-public (abandon-creation)
    (let (
        (artist tx-sender)
        (bond-data (unwrap! (map-get? creator-bonds artist) ERR-NO-ACTIVE-BOND))
        (bonded-amount (get bonded-amount bond-data))
        (abandonment-penalty (/ bonded-amount u6)) ;; ~16.7% penalty
        (return-amount (- bonded-amount abandonment-penalty))
    )
        ;; Remove bond data
        (map-delete creator-bonds artist)
        
        ;; Set extended freeze period for abandonment
        (map-set creation-freeze-periods artist stacks-block-height)
        
        ;; Update total bonded assets
        (var-set total-bonded-assets (- (var-get total-bonded-assets) bonded-amount))
        
        ;; Return assets minus penalty
        (as-contract (stx-transfer? return-amount tx-sender artist))
    )
)

;; Admin functions

;; Toggle forge status (master only)
(define-public (toggle-forge-status)
    (begin
        (asserts! (is-eq tx-sender FORGE-MASTER) ERR-PERMISSION-DENIED)
        (var-set forge-active (not (var-get forge-active)))
        (ok (var-get forge-active))
    )
)

;; Update forge capacity (master only)
(define-public (update-forge-capacity (new-capacity uint))
    (begin
        (asserts! (is-eq tx-sender FORGE-MASTER) ERR-PERMISSION-DENIED)
        (asserts! (>= new-capacity (var-get total-bonded-assets)) ERR-INVALID-BOND-SIZE)
        (var-set forge-capacity new-capacity)
        (ok new-capacity)
    )
)

;; Update inspiration multiplier (master only)
(define-public (update-inspiration-multiplier (new-multiplier uint))
    (begin
        (asserts! (is-eq tx-sender FORGE-MASTER) ERR-PERMISSION-DENIED)
        (asserts! (and (>= new-multiplier u80) (<= new-multiplier u300)) ERR-INVALID-BOND-SIZE)
        (var-set inspiration-multiplier new-multiplier)
        (ok new-multiplier)
    )
)

;; Verify creator (master only)
(define-public (verify-creator (creator principal))
    (begin
        (asserts! (is-eq tx-sender FORGE-MASTER) ERR-PERMISSION-DENIED)
        (map-set verified-creators creator true)
        (ok true)
    )
)

;; Remove creator verification (master only)
(define-public (unverify-creator (creator principal))
    (begin
        (asserts! (is-eq tx-sender FORGE-MASTER) ERR-PERMISSION-DENIED)
        (map-delete verified-creators creator)
        (ok true)
    )
)

;; Contract initialization
(begin
    ;; Set forge master as initial verified creator
    (map-set verified-creators FORGE-MASTER true)
    ;; Forge is active
    (var-set forge-active true)
)