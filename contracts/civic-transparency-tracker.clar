;; Civic Transparency Tracker Smart Contract
;; Manages government meetings, budget tracking, public participation, and accountability

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-input (err u105))
(define-constant err-closed (err u106))

;; Data Variables
(define-data-var next-meeting-id uint u1)
(define-data-var next-budget-item-id uint u1)
(define-data-var next-comment-id uint u1)
(define-data-var next-poll-id uint u1)
(define-data-var next-spending-id uint u1)
(define-data-var total-meetings uint u0)
(define-data-var total-budget-items uint u0)
(define-data-var total-public-comments uint u0)
(define-data-var total-polls uint u0)

;; Government Meetings
(define-map meetings
  uint
  {
    title: (string-ascii 200),
    meeting-type: (string-ascii 50),
    scheduled-date: uint,
    location: (string-ascii 100),
    agenda: (string-ascii 500),
    status: (string-ascii 20),
    attendees: (list 20 principal),
    decisions-made: (list 10 uint),
    minutes-hash: (string-ascii 64),
    recorded-by: principal,
    public-access: bool
  }
)

;; Meeting Decisions
(define-map meeting-decisions
  uint
  {
    meeting-id: uint,
    decision-type: (string-ascii 50),
    description: (string-ascii 300),
    vote-count-for: uint,
    vote-count-against: uint,
    vote-count-abstain: uint,
    passed: bool,
    effective-date: uint
  }
)

;; Budget Allocations
(define-map budget-items
  uint
  {
    fiscal-year: uint,
    department: (string-ascii 100),
    category: (string-ascii 50),
    allocated-amount: uint,
    spent-amount: uint,
    remaining: uint,
    last-updated: uint,
    approved-by-meeting: uint,
    status: (string-ascii 20)
  }
)

;; Spending Records
(define-map spending-records
  uint
  {
    budget-item-id: uint,
    amount: uint,
    description: (string-ascii 200),
    vendor: (string-ascii 100),
    transaction-date: uint,
    receipt-hash: (string-ascii 64),
    verified: bool,
    verified-by: (optional principal)
  }
)

;; Public Comments
(define-map public-comments
  uint
  {
    commenter: principal,
    meeting-id: (optional uint),
    budget-item-id: (optional uint),
    comment-text: (string-ascii 500),
    submitted-at: uint,
    sentiment: (string-ascii 20),
    acknowledged: bool,
    response: (string-ascii 300)
  }
)

;; Public Polls
(define-map public-polls
  uint
  {
    poll-title: (string-ascii 200),
    description: (string-ascii 300),
    created-by: principal,
    start-date: uint,
    end-date: uint,
    status: (string-ascii 20),
    total-votes: uint,
    options: (list 5 (string-ascii 100))
  }
)

;; Poll Votes
(define-map poll-votes
  { poll-id: uint, voter: principal }
  {
    option-index: uint,
    voted-at: uint,
    weight: uint
  }
)

;; Poll Results
(define-map poll-results
  { poll-id: uint, option-index: uint }
  {
    vote-count: uint,
    percentage: uint
  }
)

;; Transparency Scores
(define-map transparency-scores
  uint
  {
    period-start: uint,
    period-end: uint,
    meetings-held: uint,
    meetings-documented: uint,
    budget-items-tracked: uint,
    public-comments-received: uint,
    response-rate: uint,
    overall-score: uint
  }
)

;; Public Records Access
(define-map access-logs
  uint
  {
    requester: principal,
    record-type: (string-ascii 50),
    record-id: uint,
    accessed-at: uint,
    purpose: (string-ascii 200)
  }
)

;; Citizen Engagement Metrics
(define-map citizen-metrics
  principal
  {
    comments-submitted: uint,
    polls-participated: uint,
    meetings-attended: uint,
    last-active: uint,
    engagement-score: uint
  }
)

;; Read-only functions

(define-read-only (get-meeting (meeting-id uint))
  (map-get? meetings meeting-id)
)

(define-read-only (get-budget-item (item-id uint))
  (map-get? budget-items item-id)
)

(define-read-only (get-spending-record (spending-id uint))
  (map-get? spending-records spending-id)
)

(define-read-only (get-public-comment (comment-id uint))
  (map-get? public-comments comment-id)
)

(define-read-only (get-poll (poll-id uint))
  (map-get? public-polls poll-id)
)

(define-read-only (get-poll-vote (poll-id uint) (voter principal))
  (map-get? poll-votes { poll-id: poll-id, voter: voter })
)

(define-read-only (get-poll-results (poll-id uint) (option-index uint))
  (map-get? poll-results { poll-id: poll-id, option-index: option-index })
)

(define-read-only (get-citizen-metrics (citizen principal))
  (map-get? citizen-metrics citizen)
)

(define-read-only (get-statistics)
  {
    total-meetings: (var-get total-meetings),
    total-budget-items: (var-get total-budget-items),
    total-public-comments: (var-get total-public-comments),
    total-polls: (var-get total-polls)
  }
)

;; Public functions

;; Meeting Management
(define-public (create-meeting
  (title (string-ascii 200))
  (meeting-type (string-ascii 50))
  (scheduled-date uint)
  (location (string-ascii 100))
  (agenda (string-ascii 500))
)
  (let
    (
      (meeting-id (var-get next-meeting-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set meetings meeting-id
      {
        title: title,
        meeting-type: meeting-type,
        scheduled-date: scheduled-date,
        location: location,
        agenda: agenda,
        status: "scheduled",
        attendees: (list),
        decisions-made: (list),
        minutes-hash: "",
        recorded-by: tx-sender,
        public-access: true
      }
    )
    
    (var-set next-meeting-id (+ meeting-id u1))
    (var-set total-meetings (+ (var-get total-meetings) u1))
    
    (ok meeting-id)
  )
)

(define-public (complete-meeting (meeting-id uint) (minutes-hash (string-ascii 64)))
  (let
    (
      (meeting (unwrap! (map-get? meetings meeting-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status meeting) "scheduled") err-invalid-status)
    
    (map-set meetings meeting-id
      (merge meeting {
        status: "completed",
        minutes-hash: minutes-hash
      })
    )
    
    (ok true)
  )
)

;; Budget Management
(define-public (create-budget-item
  (fiscal-year uint)
  (department (string-ascii 100))
  (category (string-ascii 50))
  (amount uint)
  (meeting-id uint)
)
  (let
    (
      (item-id (var-get next-budget-item-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set budget-items item-id
      {
        fiscal-year: fiscal-year,
        department: department,
        category: category,
        allocated-amount: amount,
        spent-amount: u0,
        remaining: amount,
        last-updated: burn-block-height,
        approved-by-meeting: meeting-id,
        status: "active"
      }
    )
    
    (var-set next-budget-item-id (+ item-id u1))
    (var-set total-budget-items (+ (var-get total-budget-items) u1))
    
    (ok item-id)
  )
)

(define-public (record-spending
  (budget-item-id uint)
  (amount uint)
  (description (string-ascii 200))
  (vendor (string-ascii 100))
  (receipt-hash (string-ascii 64))
)
  (let
    (
      (spending-id (var-get next-spending-id))
      (budget-item (unwrap! (map-get? budget-items budget-item-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (get remaining budget-item)) err-invalid-input)
    
    (map-set spending-records spending-id
      {
        budget-item-id: budget-item-id,
        amount: amount,
        description: description,
        vendor: vendor,
        transaction-date: burn-block-height,
        receipt-hash: receipt-hash,
        verified: false,
        verified-by: none
      }
    )
    
    (map-set budget-items budget-item-id
      (merge budget-item {
        spent-amount: (+ (get spent-amount budget-item) amount),
        remaining: (- (get remaining budget-item) amount),
        last-updated: burn-block-height
      })
    )
    
    (var-set next-spending-id (+ spending-id u1))
    
    (ok spending-id)
  )
)

;; Public Participation
(define-public (submit-comment
  (meeting-id (optional uint))
  (budget-item-id (optional uint))
  (comment-text (string-ascii 500))
  (sentiment (string-ascii 20))
)
  (let
    (
      (comment-id (var-get next-comment-id))
      (metrics (default-to
        {
          comments-submitted: u0,
          polls-participated: u0,
          meetings-attended: u0,
          last-active: u0,
          engagement-score: u0
        }
        (map-get? citizen-metrics tx-sender)
      ))
    )
    (map-set public-comments comment-id
      {
        commenter: tx-sender,
        meeting-id: meeting-id,
        budget-item-id: budget-item-id,
        comment-text: comment-text,
        submitted-at: burn-block-height,
        sentiment: sentiment,
        acknowledged: false,
        response: ""
      }
    )
    
    (map-set citizen-metrics tx-sender
      (merge metrics {
        comments-submitted: (+ (get comments-submitted metrics) u1),
        last-active: burn-block-height,
        engagement-score: (+ (get engagement-score metrics) u10)
      })
    )
    
    (var-set next-comment-id (+ comment-id u1))
    (var-set total-public-comments (+ (var-get total-public-comments) u1))
    
    (ok comment-id)
  )
)

(define-public (respond-to-comment (comment-id uint) (response (string-ascii 300)))
  (let
    (
      (comment (unwrap! (map-get? public-comments comment-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set public-comments comment-id
      (merge comment {
        acknowledged: true,
        response: response
      })
    )
    
    (ok true)
  )
)

;; Polling System
(define-public (create-poll
  (title (string-ascii 200))
  (description (string-ascii 300))
  (duration uint)
  (options (list 5 (string-ascii 100)))
)
  (let
    (
      (poll-id (var-get next-poll-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set public-polls poll-id
      {
        poll-title: title,
        description: description,
        created-by: tx-sender,
        start-date: burn-block-height,
        end-date: (+ burn-block-height duration),
        status: "active",
        total-votes: u0,
        options: options
      }
    )
    
    (var-set next-poll-id (+ poll-id u1))
    (var-set total-polls (+ (var-get total-polls) u1))
    
    (ok poll-id)
  )
)

(define-public (vote-on-poll (poll-id uint) (option-index uint))
  (let
    (
      (poll (unwrap! (map-get? public-polls poll-id) err-not-found))
      (existing-vote (map-get? poll-votes { poll-id: poll-id, voter: tx-sender }))
      (metrics (default-to
        {
          comments-submitted: u0,
          polls-participated: u0,
          meetings-attended: u0,
          last-active: u0,
          engagement-score: u0
        }
        (map-get? citizen-metrics tx-sender)
      ))
      (current-results (default-to
        { vote-count: u0, percentage: u0 }
        (map-get? poll-results { poll-id: poll-id, option-index: option-index })
      ))
    )
    (asserts! (is-none existing-vote) err-already-exists)
    (asserts! (is-eq (get status poll) "active") err-closed)
    (asserts! (<= burn-block-height (get end-date poll)) err-closed)
    
    (map-set poll-votes
      { poll-id: poll-id, voter: tx-sender }
      {
        option-index: option-index,
        voted-at: burn-block-height,
        weight: u1
      }
    )
    
    (map-set poll-results
      { poll-id: poll-id, option-index: option-index }
      (merge current-results {
        vote-count: (+ (get vote-count current-results) u1)
      })
    )
    
    (map-set public-polls poll-id
      (merge poll {
        total-votes: (+ (get total-votes poll) u1)
      })
    )
    
    (map-set citizen-metrics tx-sender
      (merge metrics {
        polls-participated: (+ (get polls-participated metrics) u1),
        last-active: burn-block-height,
        engagement-score: (+ (get engagement-score metrics) u5)
      })
    )
    
    (ok true)
  )
)

(define-public (close-poll (poll-id uint))
  (let
    (
      (poll (unwrap! (map-get? public-polls poll-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status poll) "active") err-invalid-status)
    
    (map-set public-polls poll-id
      (merge poll { status: "closed" })
    )
    
    (ok true)
  )
)

