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
(define-constant POINTS_CREATE_PROPOSAL u10)
(define-constant POINTS_VOTE u5)
(define-constant POINTS_CONTRIBUTE u1)
(define-constant REPUTATION_THRESHOLD_SENIOR u100)
(define-constant REPUTATION_THRESHOLD_VETERAN u500)

(define-constant ERR_EVENT_NOT_FOUND (err u200))
(define-constant ERR_EVENT_FULL (err u201))
(define-constant ERR_ALREADY_RSVP (err u202))
(define-constant ERR_NOT_RSVP (err u203))
(define-constant ERR_EVENT_PASSED (err u204))

(define-constant ERR_BADGE_EXISTS (err u300))
(define-constant ERR_BADGE_NOT_FOUND (err u301))
(define-constant ERR_CANNOT_AWARD_SELF (err u302))
(define-constant ERR_ALREADY_HAS_BADGE (err u303))
(define-constant ERR_INSUFFICIENT_REPUTATION (err u304))
(define-constant BADGE_AWARD_THRESHOLD u50)

(define-constant ERR_CHALLENGE_NOT_FOUND (err u400))
(define-constant ERR_CHALLENGE_EXPIRED (err u401))
(define-constant ERR_ALREADY_COMPLETED (err u402))
(define-constant ERR_CHALLENGE_NOT_STARTED (err u403))
(define-constant CHALLENGE_REPUTATION_REWARD u20)

(define-data-var challenge-counter uint u0)

(define-data-var badge-counter uint u0)

(define-data-var event-counter uint u0)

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



(define-map member-reputation principal uint)
(define-map member-reputation-level principal (string-ascii 20))
(define-map reputation-history principal (list 50 {action: (string-ascii 20), points: uint, block-height: uint}))

(define-read-only (get-member-reputation (user principal))
    (default-to u0 (map-get? member-reputation user))
)

(define-read-only (get-member-reputation-level (user principal))
    (default-to "rookie" (map-get? member-reputation-level user))
)

(define-read-only (get-reputation-history (user principal))
    (default-to (list) (map-get? reputation-history user))
)

(define-read-only (calculate-reputation-level (points uint))
    (if (>= points REPUTATION_THRESHOLD_VETERAN)
        "veteran"
        (if (>= points REPUTATION_THRESHOLD_SENIOR)
            "senior"
            "rookie"
        )
    )
)

(define-read-only (can-create-special-proposal (user principal))
    (let ((level (get-member-reputation-level user)))
        (or (is-eq level "senior") (is-eq level "veteran"))
    )
)

(define-private (update-reputation (user principal) (action (string-ascii 20)) (points uint))
    (let (
        (current-reputation (get-member-reputation user))
        (new-reputation (+ current-reputation points))
        (new-level (calculate-reputation-level new-reputation))
        (current-history (get-reputation-history user))
        (new-entry {action: action, points: points, block-height: stacks-block-height})
    )
        (map-set member-reputation user new-reputation)
        (map-set member-reputation-level user new-level)
        (map-set reputation-history user (unwrap-panic (as-max-len? (append current-history new-entry) u50)))
        (ok true)
    )
)

(define-private (award-reputation-for-proposal (user principal))
    (update-reputation user "create-proposal" POINTS_CREATE_PROPOSAL)
)

(define-private (award-reputation-for-vote (user principal))
    (update-reputation user "vote" POINTS_VOTE)
)

(define-private (award-reputation-for-contribution (user principal) (amount uint))
    (let ((points (/ amount u1000000)))
        (update-reputation user "contribute" points)
    )
)

(define-public (create-proposal-with-reputation (title (string-ascii 100)) (description (string-ascii 500)) (amount uint) (recipient (optional principal)) (proposal-type (string-ascii 20)))
    (match (create-proposal title description amount recipient proposal-type)
        success (begin
            (let ((rep-result (award-reputation-for-proposal tx-sender)))
                (ok success)
            )
        )
        error (err error)
    )
)

(define-public (vote-with-reputation (proposal-id uint) (vote-for bool))
    (let ((result (vote-on-proposal proposal-id vote-for)))
        (if (is-ok result)
            (begin
                (unwrap-panic (award-reputation-for-vote tx-sender))
                result
            )
            result
        )
    )
)

(define-public (contribute-with-reputation (amount uint))
    (let ((result (contribute-to-treasury amount)))
        (if (is-ok result)
            (begin
                (unwrap-panic (award-reputation-for-contribution tx-sender amount))
                result
            )
            result
        )
    )
)

(define-read-only (get-member-full-profile (user principal))
    (if (is-member user)
        (some {
            is-member: true,
            voting-power: (get-member-voting-power user),
            reputation: (get-member-reputation user),
            reputation-level: (get-member-reputation-level user),
            can-create-special-proposal: (can-create-special-proposal user)
        })
        none
    )
)



(define-map events uint {
    id: uint,
    title: (string-ascii 100),
    description: (string-ascii 300),
    organizer: principal,
    event-date: uint,
    max-attendees: uint,
    current-attendees: uint,
    created-at: uint
})

(define-map event-rsvps {event-id: uint, attendee: principal} bool)
(define-map member-events principal (list 20 uint))

(define-read-only (get-event (event-id uint))
    (map-get? events event-id)
)

(define-read-only (get-event-count)
    (var-get event-counter)
)

(define-read-only (has-rsvp (event-id uint) (attendee principal))
    (is-some (map-get? event-rsvps {event-id: event-id, attendee: attendee}))
)

(define-read-only (get-member-events (member principal))
    (default-to (list) (map-get? member-events member))
)

(define-public (create-event (title (string-ascii 100)) (description (string-ascii 300)) (event-date uint) (max-attendees uint))
    (let (
        (event-id (+ (var-get event-counter) u1))
        (organizer tx-sender)
    )
        (asserts! (is-member organizer) ERR_NOT_MEMBER)
        (asserts! (> event-date stacks-block-height) ERR_EVENT_PASSED)
        (asserts! (> max-attendees u0) ERR_INVALID_AMOUNT)
        
        (map-set events event-id {
            id: event-id,
            title: title,
            description: description,
            organizer: organizer,
            event-date: event-date,
            max-attendees: max-attendees,
            current-attendees: u0,
            created-at: stacks-block-height
        })
        
        (var-set event-counter event-id)
        (ok event-id)
    )
)

(define-public (rsvp-event (event-id uint))
    (let (
        (event (unwrap! (map-get? events event-id) ERR_EVENT_NOT_FOUND))
        (attendee tx-sender)
    )
        (asserts! (is-member attendee) ERR_NOT_MEMBER)
        (asserts! (not (has-rsvp event-id attendee)) ERR_ALREADY_RSVP)
        (asserts! (< (get current-attendees event) (get max-attendees event)) ERR_EVENT_FULL)
        (asserts! (> (get event-date event) stacks-block-height) ERR_EVENT_PASSED)
        
        (map-set event-rsvps {event-id: event-id, attendee: attendee} true)
        (map-set events event-id (merge event {current-attendees: (+ (get current-attendees event) u1)}))
        
        (let ((current-events (get-member-events attendee)))
            (map-set member-events attendee (unwrap-panic (as-max-len? (append current-events event-id) u20)))
        )
        
        (ok true)
    )
)

(define-public (cancel-rsvp (event-id uint))
    (let (
        (event (unwrap! (map-get? events event-id) ERR_EVENT_NOT_FOUND))
        (attendee tx-sender)
    )
        (asserts! (has-rsvp event-id attendee) ERR_NOT_RSVP)
        (asserts! (> (get event-date event) stacks-block-height) ERR_EVENT_PASSED)
        
        (map-delete event-rsvps {event-id: event-id, attendee: attendee})
        (map-set events event-id (merge event {current-attendees: (- (get current-attendees event) u1)}))
        
        (ok true)
    )
)


(define-map skill-badges uint {
    id: uint,
    name: (string-ascii 50),
    description: (string-ascii 200),
    creator: principal,
    created-at: uint
})

(define-map member-badges principal (list 10 uint))
(define-map badge-holders uint (list 20 principal))

(define-read-only (get-badge (badge-id uint))
    (map-get? skill-badges badge-id)
)

(define-read-only (get-badge-count)
    (var-get badge-counter)
)

(define-read-only (get-member-badges (member principal))
    (default-to (list) (map-get? member-badges member))
)

(define-read-only (get-badge-holders (badge-id uint))
    (default-to (list) (map-get? badge-holders badge-id))
)

(define-read-only (has-badge (member principal) (badge-id uint))
    (is-some (index-of (get-member-badges member) badge-id))
)

(define-public (create-skill-badge (name (string-ascii 50)) (description (string-ascii 200)))
    (let (
        (badge-id (+ (var-get badge-counter) u1))
        (creator tx-sender)
    )
        (asserts! (is-member creator) ERR_NOT_MEMBER)
        (asserts! (>= (get-member-reputation creator) BADGE_AWARD_THRESHOLD) ERR_INSUFFICIENT_REPUTATION)
        
        (map-set skill-badges badge-id {
            id: badge-id,
            name: name,
            description: description,
            creator: creator,
            created-at: stacks-block-height
        })
        
        (var-set badge-counter badge-id)
        (ok badge-id)
    )
)

(define-public (award-badge (badge-id uint) (recipient principal))
    (let (
        (badge (unwrap! (map-get? skill-badges badge-id) ERR_BADGE_NOT_FOUND))
        (awarder tx-sender)
    )
        (asserts! (is-member awarder) ERR_NOT_MEMBER)
        (asserts! (is-member recipient) ERR_NOT_MEMBER)
        (asserts! (not (is-eq awarder recipient)) ERR_CANNOT_AWARD_SELF)
        (asserts! (not (has-badge recipient badge-id)) ERR_ALREADY_HAS_BADGE)
        (asserts! (>= (get-member-reputation awarder) BADGE_AWARD_THRESHOLD) ERR_INSUFFICIENT_REPUTATION)
        
        (let (
            (current-badges (get-member-badges recipient))
            (current-holders (get-badge-holders badge-id))
        )
            (map-set member-badges recipient (unwrap-panic (as-max-len? (append current-badges badge-id) u10)))
            (map-set badge-holders badge-id (unwrap-panic (as-max-len? (append current-holders recipient) u20)))
        )
        
        (unwrap-panic (update-reputation recipient "earn-badge" u15))
        (ok true)
    )
)

(define-map challenges uint {
    id: uint,
    title: (string-ascii 80),
    goal: (string-ascii 200),
    creator: principal,
    start-block: uint,
    end-block: uint,
    reward-points: uint,
    completions: uint
})

(define-map challenge-completions {challenge-id: uint, member: principal} uint)
(define-map member-challenges-completed principal uint)
(define-map member-challenge-streak principal uint)

(define-read-only (get-challenge (challenge-id uint))
    (map-get? challenges challenge-id)
)

(define-read-only (get-challenge-count)
    (var-get challenge-counter)
)

(define-read-only (has-completed-challenge (challenge-id uint) (member principal))
    (is-some (map-get? challenge-completions {challenge-id: challenge-id, member: member}))
)

(define-read-only (get-member-completions (member principal))
    (default-to u0 (map-get? member-challenges-completed member))
)

(define-read-only (get-member-streak (member principal))
    (default-to u0 (map-get? member-challenge-streak member))
)

(define-public (create-challenge (title (string-ascii 80)) (goal (string-ascii 200)) (duration uint) (reward-points uint))
    (let (
        (challenge-id (+ (var-get challenge-counter) u1))
        (creator tx-sender)
        (start-block stacks-block-height)
        (end-block (+ stacks-block-height duration))
    )
        (asserts! (is-member creator) ERR_NOT_MEMBER)
        (asserts! (is-eq (get-member-reputation-level creator) "veteran") ERR_INSUFFICIENT_REPUTATION)
        (asserts! (> duration u0) ERR_INVALID_AMOUNT)
        
        (map-set challenges challenge-id {
            id: challenge-id,
            title: title,
            goal: goal,
            creator: creator,
            start-block: start-block,
            end-block: end-block,
            reward-points: reward-points,
            completions: u0
        })
        
        (var-set challenge-counter challenge-id)
        (ok challenge-id)
    )
)

(define-public (complete-challenge (challenge-id uint))
    (let (
        (challenge (unwrap! (map-get? challenges challenge-id) ERR_CHALLENGE_NOT_FOUND))
        (member tx-sender)
        (current-block stacks-block-height)
    )
        (asserts! (is-member member) ERR_NOT_MEMBER)
        (asserts! (>= current-block (get start-block challenge)) ERR_CHALLENGE_NOT_STARTED)
        (asserts! (<= current-block (get end-block challenge)) ERR_CHALLENGE_EXPIRED)
        (asserts! (not (has-completed-challenge challenge-id member)) ERR_ALREADY_COMPLETED)
        
        (map-set challenge-completions {challenge-id: challenge-id, member: member} current-block)
        (map-set challenges challenge-id (merge challenge {completions: (+ (get completions challenge) u1)}))
        (map-set member-challenges-completed member (+ (get-member-completions member) u1))
        (map-set member-challenge-streak member (+ (get-member-streak member) u1))
        
        (unwrap-panic (update-reputation member "challenge-complete" (get reward-points challenge)))
        (ok true)
    )
)