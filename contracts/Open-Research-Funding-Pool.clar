(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-PROPOSAL-EXISTS (err u409))
(define-constant ERR-ALREADY-VOTED (err u410))
(define-constant ERR-VOTING-ENDED (err u411))
(define-constant ERR-INSUFFICIENT-FUNDS (err u412))
(define-constant ERR-MILESTONE-NOT-READY (err u413))
(define-constant ERR-INVALID-STATUS (err u414))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant VOTING-PERIOD u144)
(define-constant MIN-VOTE-THRESHOLD u1000)
(define-constant PROPOSAL-DEPOSIT u100)

(define-data-var next-proposal-id uint u1)
(define-data-var total-pool-funds uint u0)

(define-map proposals
  { proposal-id: uint }
  {
    researcher: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    total-funding: uint,
    milestones: uint,
    submitted-at: uint,
    voting-ends-at: uint,
    yes-votes: uint,
    no-votes: uint,
    status: (string-ascii 20),
    current-milestone: uint
  }
)

(define-map proposal-milestones
  { proposal-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    funding-amount: uint,
    completed: bool,
    verified: bool,
    completion-block: (optional uint)
  }
)

(define-map user-votes
  { proposal-id: uint, voter: principal }
  { vote: bool }
)

(define-map user-tokens
  { user: principal }
  { balance: uint }
)

(define-map oracle-verifications
  { proposal-id: uint, milestone-id: uint }
  { verified-by: principal, verified-at: uint }
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-milestone (proposal-id uint) (milestone-id uint))
  (map-get? proposal-milestones { proposal-id: proposal-id, milestone-id: milestone-id })
)

(define-read-only (get-user-vote (proposal-id uint) (voter principal))
  (map-get? user-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-user-tokens (user principal))
  (default-to u0 (get balance (map-get? user-tokens { user: user })))
)

(define-read-only (get-total-pool-funds)
  (var-get total-pool-funds)
)

(define-read-only (get-next-proposal-id)
  (var-get next-proposal-id)
)

(define-public (mint-tokens (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (let ((current-balance (get-user-tokens tx-sender)))
      (map-set user-tokens 
        { user: tx-sender }
        { balance: (+ current-balance amount) }
      )
      (ok amount)
    )
  )
)

(define-public (deposit-to-pool (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set total-pool-funds (+ (var-get total-pool-funds) amount))
    (ok amount)
  )
)

(define-public (submit-proposal 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (total-funding uint)
    (milestones uint)
  )
  (let (
    (proposal-id (var-get next-proposal-id))
  )
    (asserts! (> total-funding u0) ERR-INVALID-AMOUNT)
    (asserts! (> milestones u0) ERR-INVALID-AMOUNT)
    (asserts! (<= milestones u10) ERR-INVALID-AMOUNT)
    (asserts! (>= (get-user-tokens tx-sender) PROPOSAL-DEPOSIT) ERR-INSUFFICIENT-FUNDS)
    
    (map-set user-tokens
      { user: tx-sender }
      { balance: (- (get-user-tokens tx-sender) PROPOSAL-DEPOSIT) }
    )
    
    (map-set proposals
      { proposal-id: proposal-id }
      {
        researcher: tx-sender,
        title: title,
        description: description,
        total-funding: total-funding,
        milestones: milestones,
        submitted-at: stacks-block-height,
        voting-ends-at: (+ stacks-block-height VOTING-PERIOD),
        yes-votes: u0,
        no-votes: u0,
        status: "voting",
        current-milestone: u0
      }
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (add-milestone 
    (proposal-id uint)
    (milestone-id uint)
    (description (string-ascii 200))
    (funding-amount uint)
  )
  (let ((proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND)))
    (asserts! (is-eq (get researcher proposal) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> funding-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= milestone-id (get milestones proposal)) ERR-INVALID-AMOUNT)
    
    (map-set proposal-milestones
      { proposal-id: proposal-id, milestone-id: milestone-id }
      {
        description: description,
        funding-amount: funding-amount,
        completed: false,
        verified: false,
        completion-block: none
      }
    )
    (ok true)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let ((proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND)))
    (asserts! (is-none (get-user-vote proposal-id tx-sender)) ERR-ALREADY-VOTED)
    (asserts! (< stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-ENDED)
    (asserts! (> (get-user-tokens tx-sender) u0) ERR-UNAUTHORIZED)
    
    (map-set user-votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote }
    )
    
    (if vote
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { yes-votes: (+ (get yes-votes proposal) (get-user-tokens tx-sender)) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { no-votes: (+ (get no-votes proposal) (get-user-tokens tx-sender)) })
      )
    )
    (ok true)
  )
)

(define-public (finalize-voting (proposal-id uint))
  (let ((proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND)))
    (asserts! (>= stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-ENDED)
    (asserts! (is-eq (get status proposal) "voting") ERR-INVALID-STATUS)
    
    (let ((total-votes (+ (get yes-votes proposal) (get no-votes proposal))))
      (if (and 
            (>= total-votes MIN-VOTE-THRESHOLD)
            (> (get yes-votes proposal) (get no-votes proposal))
          )
        (begin
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { status: "approved" })
          )
          (ok "approved")
        )
        (begin
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { status: "rejected" })
          )
          (map-set user-tokens
            { user: (get researcher proposal) }
            { balance: (+ (get-user-tokens (get researcher proposal)) PROPOSAL-DEPOSIT) }
          )
          (ok "rejected")
        )
      )
    )
  )
)

(define-public (complete-milestone (proposal-id uint) (milestone-id uint))
  (let (
    (proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND))
    (milestone (unwrap! (get-milestone proposal-id milestone-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq (get researcher proposal) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status proposal) "approved") ERR-INVALID-STATUS)
    (asserts! (is-eq milestone-id (+ (get current-milestone proposal) u1)) ERR-MILESTONE-NOT-READY)
    
    (map-set proposal-milestones
      { proposal-id: proposal-id, milestone-id: milestone-id }
      (merge milestone { 
        completed: true,
        completion-block: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

(define-public (verify-milestone (proposal-id uint) (milestone-id uint))
  (let (
    (proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND))
    (milestone (unwrap! (get-milestone proposal-id milestone-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (get completed milestone) ERR-MILESTONE-NOT-READY)
    
    (map-set proposal-milestones
      { proposal-id: proposal-id, milestone-id: milestone-id }
      (merge milestone { verified: true })
    )
    
    (map-set oracle-verifications
      { proposal-id: proposal-id, milestone-id: milestone-id }
      { verified-by: tx-sender, verified-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (release-milestone-funds (proposal-id uint) (milestone-id uint))
  (let (
    (proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND))
    (milestone (unwrap! (get-milestone proposal-id milestone-id) ERR-NOT-FOUND))
  )
    (asserts! (get verified milestone) ERR-MILESTONE-NOT-READY)
    (asserts! (>= (var-get total-pool-funds) (get funding-amount milestone)) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? (get funding-amount milestone) tx-sender (get researcher proposal))))
    (var-set total-pool-funds (- (var-get total-pool-funds) (get funding-amount milestone)))
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { current-milestone: milestone-id })
    )
    
    (if (is-eq milestone-id (get milestones proposal))
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { status: "completed" })
      )
      true
    )
    (ok (get funding-amount milestone))
  )
)
