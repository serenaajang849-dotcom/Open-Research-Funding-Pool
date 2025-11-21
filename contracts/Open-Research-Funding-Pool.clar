(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-PROPOSAL-EXISTS (err u409))
(define-constant ERR-ALREADY-VOTED (err u410))
(define-constant ERR-VOTING-ENDED (err u411))
(define-constant ERR-INSUFFICIENT-FUNDS (err u412))
(define-constant ERR-MILESTONE-NOT-READY (err u413))
(define-constant ERR-INVALID-STATUS (err u414))
(define-constant ERR-SELF-DELEGATION (err u415))
(define-constant ERR-NO-DELEGATION (err u416))
(define-constant ERR-REPUTATION-LOCKED (err u417))
(define-constant ERR-INVALID-TIER (err u418))
(define-constant ERR-AMENDMENT-LIMIT (err u419))
(define-constant ERR-TOO-EARLY (err u420))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant VOTING-PERIOD u144)
(define-constant MIN-VOTE-THRESHOLD u1000)
(define-constant PROPOSAL-DEPOSIT u100)
(define-constant BASE-REPUTATION-SCORE u100)
(define-constant MILESTONE-SUCCESS-BONUS u50)
(define-constant PROPOSAL-FAIL-PENALTY u25)
(define-constant REPUTATION-DECAY-PERIOD u8640)
(define-constant MIN-REPUTATION-THRESHOLD u50)
(define-constant MAX-AMENDMENTS u3)
(define-constant MIN-BLOCKS-BEFORE-AMENDMENT u24)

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
    current-milestone: uint,
    amendment-count: uint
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

(define-map user-delegations
  { delegator: principal }
  { delegate: principal, delegated-at: uint }
)

(define-map delegate-power
  { delegate: principal }
  { total-delegated-power: uint, active-delegators: uint }
)

(define-map researcher-reputation
  { researcher: principal }
  {
    score: uint,
    tier: (string-ascii 10),
    completed-milestones: uint,
    failed-proposals: uint,
    total-funding-received: uint,
    last-activity: uint
  }
)

(define-map reputation-history
  { researcher: principal, record-id: uint }
  {
    event-type: (string-ascii 20),
    score-change: int,
    proposal-id: uint,
    timestamp: uint
  }
)

(define-map proposal-amendments
  { proposal-id: uint, amendment-id: uint }
  {
    old-title: (string-ascii 100),
    old-description: (string-ascii 500),
    old-funding: uint,
    new-title: (string-ascii 100),
    new-description: (string-ascii 500),
    new-funding: uint,
    amended-at: uint,
    reason: (string-ascii 300)
  }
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

(define-read-only (get-user-delegation (delegator principal))
  (map-get? user-delegations { delegator: delegator })
)

(define-read-only (get-delegate-power (delegate principal))
  (default-to { total-delegated-power: u0, active-delegators: u0 }
    (map-get? delegate-power { delegate: delegate })
  )
)

(define-read-only (get-effective-voting-power (user principal))
  (let (
    (tokens (get-user-tokens user))
    (delegation (get-user-delegation user))
  )
    (if (is-some delegation)
      u0
      (+ tokens (get total-delegated-power (get-delegate-power user)))
    )
  )
)

(define-read-only (get-researcher-reputation (researcher principal))
  (default-to 
    {
      score: BASE-REPUTATION-SCORE,
      tier: "bronze",
      completed-milestones: u0,
      failed-proposals: u0,
      total-funding-received: u0,
      last-activity: u0
    }
    (map-get? researcher-reputation { researcher: researcher })
  )
)

(define-read-only (calculate-reputation-tier (score uint))
  (if (>= score u500)
    "diamond"
    (if (>= score u300)
      "gold"
      (if (>= score u200)
        "silver"
        "bronze"
      )
    )
  )
)

(define-read-only (get-reputation-multiplier (researcher principal))
  (let ((tier (get tier (get-researcher-reputation researcher))))
    (if (is-eq tier "diamond")
      u15
      (if (is-eq tier "gold")
        u12
        (if (is-eq tier "silver")
          u8
          u5
        )
      )
    )
  )
)

(define-read-only (get-amendment (proposal-id uint) (amendment-id uint))
  (map-get? proposal-amendments { proposal-id: proposal-id, amendment-id: amendment-id })
)

(define-read-only (can-amend-proposal (proposal-id uint) (researcher principal))
  (match (get-proposal proposal-id)
    proposal
    (let (
      (is-researcher (is-eq (get researcher proposal) researcher))
      (is-voting (is-eq (get status proposal) "voting"))
      (below-limit (< (get amendment-count proposal) MAX-AMENDMENTS))
      (time-elapsed (>= (- stacks-block-height (get submitted-at proposal)) MIN-BLOCKS-BEFORE-AMENDMENT))
      (not-ended (< stacks-block-height (get voting-ends-at proposal)))
    )
      (and is-researcher is-voting below-limit time-elapsed not-ended)
    )
    false
  )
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

(define-public (delegate-voting-power (delegate principal))
  (let (
    (delegator-tokens (get-user-tokens tx-sender))
    (current-delegation (get-user-delegation tx-sender))
    (delegate-info (get-delegate-power delegate))
  )
    (asserts! (not (is-eq tx-sender delegate)) ERR-SELF-DELEGATION)
    (asserts! (> delegator-tokens u0) ERR-INVALID-AMOUNT)
    (asserts! (is-none current-delegation) ERR-ALREADY-VOTED)
    
    (map-set user-delegations
      { delegator: tx-sender }
      { delegate: delegate, delegated-at: stacks-block-height }
    )
    
    (map-set delegate-power
      { delegate: delegate }
      {
        total-delegated-power: (+ (get total-delegated-power delegate-info) delegator-tokens),
        active-delegators: (+ (get active-delegators delegate-info) u1)
      }
    )
    (ok delegate)
  )
)

(define-public (undelegate-voting-power)
  (let (
    (delegator-tokens (get-user-tokens tx-sender))
    (delegation (unwrap! (get-user-delegation tx-sender) ERR-NO-DELEGATION))
    (delegate (get delegate delegation))
    (delegate-info (get-delegate-power delegate))
  )
    (map-delete user-delegations { delegator: tx-sender })
    
    (map-set delegate-power
      { delegate: delegate }
      {
        total-delegated-power: (- (get total-delegated-power delegate-info) delegator-tokens),
        active-delegators: (- (get active-delegators delegate-info) u1)
      }
    )
    (ok delegate)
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
    (researcher-rep (get-researcher-reputation tx-sender))
  )
    (asserts! (> total-funding u0) ERR-INVALID-AMOUNT)
    (asserts! (> milestones u0) ERR-INVALID-AMOUNT)
    (asserts! (<= milestones u10) ERR-INVALID-AMOUNT)
    (asserts! (>= (get-user-tokens tx-sender) PROPOSAL-DEPOSIT) ERR-INSUFFICIENT-FUNDS)
    (asserts! (>= (get score researcher-rep) MIN-REPUTATION-THRESHOLD) ERR-REPUTATION-LOCKED)
    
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
        current-milestone: u0,
        amendment-count: u0
      }
    )
    
    (begin
      (var-set next-proposal-id (+ proposal-id u1))
      (update-reputation-activity tx-sender)
      (ok proposal-id)
    )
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
  (let (
    (proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND))
    (voting-power (get-effective-voting-power tx-sender))
  )
    (asserts! (is-none (get-user-vote proposal-id tx-sender)) ERR-ALREADY-VOTED)
    (asserts! (< stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-ENDED)
    (asserts! (> voting-power u0) ERR-UNAUTHORIZED)
    
    (map-set user-votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote }
    )
    
    (if vote
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { yes-votes: (+ (get yes-votes proposal) voting-power) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { no-votes: (+ (get no-votes proposal) voting-power) })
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
          (begin
            (update-reputation-on-failure (get researcher proposal) proposal-id)
            (ok "rejected")
          )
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
    
    (begin
      (update-reputation-on-milestone-success (get researcher proposal) proposal-id (get funding-amount milestone))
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
)

(define-private (update-reputation-activity (researcher principal))
  (let ((current-rep (get-researcher-reputation researcher)))
    (map-set researcher-reputation
      { researcher: researcher }
      (merge current-rep { last-activity: stacks-block-height })
    )
    true
  )
)

(define-private (update-reputation-on-milestone-success (researcher principal) (proposal-id uint) (funding-amount uint))
  (let (
    (current-rep (get-researcher-reputation researcher))
    (new-score (+ (get score current-rep) MILESTONE-SUCCESS-BONUS))
    (new-tier (calculate-reputation-tier new-score))
  )
    (map-set researcher-reputation
      { researcher: researcher }
      {
        score: new-score,
        tier: new-tier,
        completed-milestones: (+ (get completed-milestones current-rep) u1),
        failed-proposals: (get failed-proposals current-rep),
        total-funding-received: (+ (get total-funding-received current-rep) funding-amount),
        last-activity: stacks-block-height
      }
    )
    true
  )
)

(define-private (update-reputation-on-failure (researcher principal) (proposal-id uint))
  (let (
    (current-rep (get-researcher-reputation researcher))
    (new-score (if (> (get score current-rep) PROPOSAL-FAIL-PENALTY)
                   (- (get score current-rep) PROPOSAL-FAIL-PENALTY)
                   u0))
    (new-tier (calculate-reputation-tier new-score))
  )
    (map-set researcher-reputation
      { researcher: researcher }
      {
        score: new-score,
        tier: new-tier,
        completed-milestones: (get completed-milestones current-rep),
        failed-proposals: (+ (get failed-proposals current-rep) u1),
        total-funding-received: (get total-funding-received current-rep),
        last-activity: stacks-block-height
      }
    )
    true
  )
)

(define-public (initialize-reputation)
  (let ((existing-rep (map-get? researcher-reputation { researcher: tx-sender })))
    (asserts! (is-none existing-rep) ERR-PROPOSAL-EXISTS)
    (map-set researcher-reputation
      { researcher: tx-sender }
      {
        score: BASE-REPUTATION-SCORE,
        tier: "bronze",
        completed-milestones: u0,
        failed-proposals: u0,
        total-funding-received: u0,
        last-activity: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (amend-proposal
    (proposal-id uint)
    (new-title (optional (string-ascii 100)))
    (new-description (optional (string-ascii 500)))
    (new-funding (optional uint))
    (reason (string-ascii 300))
  )
  (let ((proposal (unwrap! (get-proposal proposal-id) ERR-NOT-FOUND)))
    (asserts! (is-eq (get researcher proposal) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status proposal) "voting") ERR-INVALID-STATUS)
    (asserts! (< (get amendment-count proposal) MAX-AMENDMENTS) ERR-AMENDMENT-LIMIT)
    (asserts! (>= (- stacks-block-height (get submitted-at proposal)) MIN-BLOCKS-BEFORE-AMENDMENT) ERR-TOO-EARLY)
    (asserts! (< stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-ENDED)
    
    (let (
      (old-title (get title proposal))
      (old-description (get description proposal))
      (old-funding (get total-funding proposal))
      (updated-title (default-to old-title new-title))
      (updated-description (default-to old-description new-description))
      (updated-funding (default-to old-funding new-funding))
      (amendment-id (+ (get amendment-count proposal) u1))
    )
      (asserts! (> updated-funding u0) ERR-INVALID-AMOUNT)
      
      (map-set proposal-amendments
        { proposal-id: proposal-id, amendment-id: amendment-id }
        {
          old-title: old-title,
          old-description: old-description,
          old-funding: old-funding,
          new-title: updated-title,
          new-description: updated-description,
          new-funding: updated-funding,
          amended-at: stacks-block-height,
          reason: reason
        }
      )
      
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal {
          title: updated-title,
          description: updated-description,
          total-funding: updated-funding,
          amendment-count: amendment-id
        })
      )
      
      (ok amendment-id)
    )
  )
)
