(define-constant ERR_NOT_MEMBER (err u106))
(define-constant ERR_CANNOT_ENDORSE_SELF (err u500))
(define-constant ERR_ENDORSEMENT_LIMIT_REACHED (err u501))
(define-constant ERR_ALREADY_ENDORSED (err u502))
(define-constant ERR_INVALID_CATEGORY (err u503))
(define-constant ENDORSEMENT_LIMIT u10)
(define-constant VOTING_POWER_MULTIPLIER u100)

(define-map endorsements {endorsee: principal, endorser: principal} {
    category: (string-ascii 30),
    message: (string-ascii 150),
    timestamp: uint
})

(define-map endorsement-count principal uint)
(define-map endorsements-given principal uint)
(define-map category-scores {member: principal, category: (string-ascii 30)} uint)
(define-map influence-multiplier principal uint)

(define-read-only (get-endorsement-count (member principal))
    (default-to u0 (map-get? endorsement-count member))
)

(define-read-only (get-endorsements-given (member principal))
    (default-to u0 (map-get? endorsements-given member))
)

(define-read-only (get-category-score (member principal) (category (string-ascii 30)))
    (default-to u0 (map-get? category-scores {member: member, category: category}))
)

(define-read-only (get-influence-multiplier (member principal))
    (default-to u100 (map-get? influence-multiplier member))
)

(define-read-only (has-endorsed (endorsee principal) (endorser principal))
    (is-some (map-get? endorsements {endorsee: endorsee, endorser: endorser}))
)

(define-read-only (calculate-influence (endorsement-total uint))
    (if (>= endorsement-total u50)
        u150
        (if (>= endorsement-total u20)
            u125
            u100
        )
    )
)

(define-read-only (get-boosted-voting-power (member principal) (base-power uint))
    (let ((multiplier (get-influence-multiplier member)))
        (/ (* base-power multiplier) VOTING_POWER_MULTIPLIER)
    )
)

(define-public (endorse-member (endorsee principal) (category (string-ascii 30)) (message (string-ascii 150)))
    (let (
        (endorser tx-sender)
        (given-count (get-endorsements-given endorser))
        (current-score (get-category-score endorsee category))
        (total-endorsements (+ (get-endorsement-count endorsee) u1))
    )
        (asserts! (not (is-eq endorser endorsee)) ERR_CANNOT_ENDORSE_SELF)
        (asserts! (not (has-endorsed endorsee endorser)) ERR_ALREADY_ENDORSED)
        (asserts! (<= given-count ENDORSEMENT_LIMIT) ERR_ENDORSEMENT_LIMIT_REACHED)
        
        (map-set endorsements {endorsee: endorsee, endorser: endorser} {
            category: category,
            message: message,
            timestamp: stacks-block-height
        })
        
        (map-set endorsement-count endorsee total-endorsements)
        (map-set endorsements-given endorser (+ given-count u1))
        (map-set category-scores {member: endorsee, category: category} (+ current-score u1))
        (map-set influence-multiplier endorsee (calculate-influence total-endorsements))
        
        (ok true)
    )
)
