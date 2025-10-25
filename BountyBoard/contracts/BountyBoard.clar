;; BountyBoard - Decentralized Task Reward System
;; A transparent bounty and task completion platform on Stacks

;; Constants
(define-constant contract-deployer tx-sender)
(define-constant err-deployer-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-campaign-not-active (err u104))
(define-constant err-campaign-expired (err u105))
(define-constant err-already-claimed (err u106))
(define-constant err-unauthorized (err u107))

;; Data Variables
(define-data-var campaign-counter uint u0)
(define-data-var commission-rate-basis-points uint u200) ;; 2% (in basis points)

;; Data Maps
(define-map bounty-campaigns
  uint
  {
    name: (string-ascii 50),
    details: (string-ascii 500),
    sponsor: principal,
    prize-pool: uint,
    total-claims: uint,
    launch-block: uint,
    expiry-block: uint,
    open: bool,
    completed: bool
  }
)

(define-map tasks
  { campaign-id: uint, task-id: uint }
  {
    assignee: principal,
    name: (string-ascii 50),
    details: (string-ascii 500),
    reward-paid: uint,
    claimant-count: uint,
    open: bool
  }
)

(define-map task-counter
  uint
  uint
)

(define-map claim-records
  { campaign-id: uint, task-id: uint, claimant: principal }
  {
    amount: uint,
    block-claimed: uint
  }
)

(define-map task-claimants
  { campaign-id: uint, task-id: uint }
  (list 1000 principal)
)

;; Read-only functions
(define-read-only (get-bounty-campaign (campaign-id uint))
  (map-get? bounty-campaigns campaign-id)
)

(define-read-only (get-task (campaign-id uint) (task-id uint))
  (map-get? tasks { campaign-id: campaign-id, task-id: task-id })
)

(define-read-only (get-claim-record (campaign-id uint) (task-id uint) (claimant principal))
  (map-get? claim-records { campaign-id: campaign-id, task-id: task-id, claimant: claimant })
)

(define-read-only (get-campaign-counter)
  (var-get campaign-counter)
)

(define-read-only (get-task-count (campaign-id uint))
  (default-to u0 (map-get? task-counter campaign-id))
)

;; Helper function for square root using lookup table approach
;; This calculates sqrt for common claimant count values
(define-read-only (calculate-sqrt (n uint))
  (if (<= n u1)
    n
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      (if (<= n u144)
                        u12
                        (if (<= n u196)
                          u14
                          (if (<= n u256)
                            u16
                            (if (<= n u400)
                              u20
                              (if (<= n u625)
                                u25
                                (if (<= n u900)
                                  u30
                                  (if (<= n u1600)
                                    u40
                                    (if (<= n u2500)
                                      u50
                                      (if (<= n u10000)
                                        u100
                                        (if (<= n u40000)
                                          u200
                                          (if (<= n u90000)
                                            u300
                                            (if (<= n u160000)
                                              u400
                                              (if (<= n u1000000)
                                                u1000
                                                u1000
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Calculate bonus payout for a task using quadratic formula
(define-read-only (calculate-bonus-payout (campaign-id uint) (task-id uint))
  (let
    (
      (campaign-info (unwrap! (get-bounty-campaign campaign-id) u0))
      (task-info (unwrap! (get-task campaign-id task-id) u0))
      (available-pool (get prize-pool campaign-info))
      (num-claimants (get claimant-count task-info))
    )
    ;; Quadratic funding formula: sqrt(claimant-count) * base-amount
    ;; In production, calculate sum of sqrt of individual claims
    (if (> num-claimants u0)
      (* (calculate-sqrt num-claimants) u1000000) ;; 1 STX per sqrt of claimants
      u0
    )
  )
)

;; Public functions

;; Initialize a new bounty campaign
(define-public (create-bounty-campaign 
  (name (string-ascii 50))
  (details (string-ascii 500))
  (duration-blocks uint))
  (let
    (
      (new-campaign-id (+ (var-get campaign-counter) u1))
      (launch-block stacks-block-height)
      (expiry-block (+ stacks-block-height duration-blocks))
    )
    (map-set bounty-campaigns new-campaign-id {
      name: name,
      details: details,
      sponsor: tx-sender,
      prize-pool: u0,
      total-claims: u0,
      launch-block: launch-block,
      expiry-block: expiry-block,
      open: true,
      completed: false
    })
    (var-set campaign-counter new-campaign-id)
    (map-set task-counter new-campaign-id u0)
    (ok new-campaign-id)
  )
)

;; Contribute to prize pool
(define-public (fund-prize-pool (campaign-id uint) (amount uint))
  (let
    (
      (campaign-info (unwrap! (get-bounty-campaign campaign-id) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set bounty-campaigns campaign-id
      (merge campaign-info { prize-pool: (+ (get prize-pool campaign-info) amount) })
    )
    (ok true)
  )
)

;; Add a task to a bounty campaign
(define-public (post-task
  (campaign-id uint)
  (name (string-ascii 50))
  (details (string-ascii 500)))
  (let
    (
      (campaign-info (unwrap! (get-bounty-campaign campaign-id) err-not-found))
      (current-task-count (get-task-count campaign-id))
      (new-task-id (+ current-task-count u1))
    )
    (asserts! (get open campaign-info) err-campaign-not-active)
    (asserts! (< stacks-block-height (get expiry-block campaign-info)) err-campaign-expired)
    
    (map-set tasks 
      { campaign-id: campaign-id, task-id: new-task-id }
      {
        assignee: tx-sender,
        name: name,
        details: details,
        reward-paid: u0,
        claimant-count: u0,
        open: true
      }
    )
    (map-set task-counter campaign-id new-task-id)
    (ok new-task-id)
  )
)

;; Submit claim for a task
(define-public (submit-claim (campaign-id uint) (task-id uint) (amount uint))
  (let
    (
      (campaign-info (unwrap! (get-bounty-campaign campaign-id) err-not-found))
      (task-info (unwrap! (get-task campaign-id task-id) err-not-found))
      (existing-claim (get-claim-record campaign-id task-id tx-sender))
    )
    (asserts! (get open campaign-info) err-campaign-not-active)
    (asserts! (>= stacks-block-height (get launch-block campaign-info)) err-campaign-not-active)
    (asserts! (< stacks-block-height (get expiry-block campaign-info)) err-campaign-expired)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-none existing-claim) err-already-claimed)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record claim
    (map-set claim-records
      { campaign-id: campaign-id, task-id: task-id, claimant: tx-sender }
      { amount: amount, block-claimed: stacks-block-height }
    )
    
    ;; Update task stats
    (map-set tasks
      { campaign-id: campaign-id, task-id: task-id }
      (merge task-info {
        reward-paid: (+ (get reward-paid task-info) amount),
        claimant-count: (+ (get claimant-count task-info) u1)
      })
    )
    
    ;; Update campaign stats
    (map-set bounty-campaigns campaign-id
      (merge campaign-info {
        total-claims: (+ (get total-claims campaign-info) amount)
      })
    )
    
    (ok true)
  )
)

;; Finalize bounty campaign and enable payouts
(define-public (finalize-bounty-campaign (campaign-id uint))
  (let
    (
      (campaign-info (unwrap! (get-bounty-campaign campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get sponsor campaign-info)) err-unauthorized)
    (asserts! (>= stacks-block-height (get expiry-block campaign-info)) err-campaign-not-active)
    (asserts! (not (get completed campaign-info)) err-already-exists)
    
    (map-set bounty-campaigns campaign-id
      (merge campaign-info { completed: true, open: false })
    )
    (ok true)
  )
)

;; Collect reward (for task assignees after campaign completes)
(define-public (collect-reward (campaign-id uint) (task-id uint))
  (let
    (
      (campaign-info (unwrap! (get-bounty-campaign campaign-id) err-not-found))
      (task-info (unwrap! (get-task campaign-id task-id) err-not-found))
      (bonus-payout (calculate-bonus-payout campaign-id task-id))
      (total-reward (+ (get reward-paid task-info) bonus-payout))
    )
    (asserts! (is-eq tx-sender (get assignee task-info)) err-unauthorized)
    (asserts! (get completed campaign-info) err-campaign-not-active)
    
    ;; Transfer funds from contract to task assignee
    (try! (as-contract (stx-transfer? total-reward tx-sender (get assignee task-info))))
    
    ;; Mark task as inactive
    (map-set tasks
      { campaign-id: campaign-id, task-id: task-id }
      (merge task-info { open: false })
    )
    
    (ok total-reward)
  )
)

;; Admin function to adjust commission rate
(define-public (update-commission-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-deployer) err-deployer-only)
    (asserts! (<= new-rate u1000) err-invalid-amount) ;; Max 10%
    (var-set commission-rate-basis-points new-rate)
    (ok true)
  )
)