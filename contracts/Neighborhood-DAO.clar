(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_VOTED (err u101))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u102))
(define-constant ERR_VOTING_ENDED (err u103))
(define-constant ERR_VOTING_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))
(define-constant ERR_NOT_MEMBER (err u106))
(define-constant ERR_ALREADY_MEMBER (err u107))
(define-constant ERR_INVALID_AMOUNT (err u108))

(define-data-var proposal-counter uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var voting-period uint u144)

(define-map members principal bool)
(define-map member-voting-power principal uint)
(define-map proposals uint {
    id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposer: principal,
    amount: uint,
    recipient: (optional principal),
    votes-for: uint,
    votes-against: uint,
    start-block: uint,
    end-block: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
})
(define-map votes {proposal-id: uint, voter: principal} bool)

(define-read-only (is-member (user principal))
    (default-to false (map-get? members user))
)

(define-read-only (get-member-voting-power (user principal))
    (default-to u0 (map-get? member-voting-power user))
)

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
    (is-some (map-get? votes {proposal-id: proposal-id, voter: voter}))
)

(define-read-only (get-voting-period)
    (var-get voting-period)
)

(define-public (join-dao)
    (let ((caller tx-sender))
        (asserts! (not (is-member caller)) ERR_ALREADY_MEMBER)
        (map-set members caller true)
        (map-set member-voting-power caller u1)
        (ok true)
    )
)

(define-public (contribute-to-treasury (amount uint))
    (let ((caller tx-sender))
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-member caller) ERR_NOT_MEMBER)
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (map-set member-voting-power caller (+ (get-member-voting-power caller) (/ amount u1000000)))
        (ok true)
    )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount uint) (recipient (optional principal)) (proposal-type (string-ascii 20)))
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
        (start-block stacks-block-height)
        (end-block (+ stacks-block-height (var-get voting-period)))
    )
        (asserts! (is-member tx-sender) ERR_NOT_MEMBER)
        (map-set proposals proposal-id {
            id: proposal-id,
            title: title,
            description: description,
            proposer: tx-sender,
            amount: amount,
            recipient: recipient,
            votes-for: u0,
            votes-against: u0,
            start-block: start-block,
            end-block: end-block,
            executed: false,
            proposal-type: proposal-type
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (voter tx-sender)
        (voting-power (get-member-voting-power voter))
        (current-block stacks-block-height)
    )
        (asserts! (is-member voter) ERR_NOT_MEMBER)
        (asserts! (not (has-voted proposal-id voter)) ERR_ALREADY_VOTED)
        (asserts! (<= current-block (get end-block proposal)) ERR_VOTING_ENDED)
        (asserts! (>= current-block (get start-block proposal)) ERR_VOTING_ENDED)
        
        (map-set votes {proposal-id: proposal-id, voter: voter} vote-for)
        
        (if vote-for
            (map-set proposals proposal-id (merge proposal {votes-for: (+ (get votes-for proposal) voting-power)}))
            (map-set proposals proposal-id (merge proposal {votes-against: (+ (get votes-against proposal) voting-power)}))
        )
        (ok true)
    )
)

(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (current-block stacks-block-height)
    )
        (asserts! (> current-block (get end-block proposal)) ERR_VOTING_ACTIVE)
        (asserts! (not (get executed proposal)) ERR_VOTING_ACTIVE)
        (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_NOT_AUTHORIZED)
        
        (if (is-eq (get proposal-type proposal) "payment")
            (begin
                (asserts! (>= (var-get treasury-balance) (get amount proposal)) ERR_INSUFFICIENT_BALANCE)
                (asserts! (is-some (get recipient proposal)) ERR_NOT_AUTHORIZED)
                (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (unwrap-panic (get recipient proposal)))))
                (var-set treasury-balance (- (var-get treasury-balance) (get amount proposal)))
            )
            true
        )
        
        (map-set proposals proposal-id (merge proposal {executed: true}))
        (ok true)
    )
)

(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (var-set voting-period new-period)
        (ok true)
    )
)

(define-public (emergency-withdraw (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (<= amount (var-get treasury-balance)) ERR_INSUFFICIENT_BALANCE)
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (ok true)
    )
)

(define-read-only (get-proposal-status (proposal-id uint))
    (ok (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND)))
        (if (get executed proposal)
            "executed"
            (if (> stacks-block-height (get end-block proposal))
                (if (> (get votes-for proposal) (get votes-against proposal))
                    "passed"
                    "failed"
                )
                "active"
            )
        )
    ))
)

(define-read-only (get-member-info (user principal))
    (if (is-member user)
        (some {
            is-member: true,
            voting-power: (get-member-voting-power user)
        })
        none
    )
)
