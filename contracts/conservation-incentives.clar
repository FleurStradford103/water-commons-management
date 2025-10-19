;; Conservation Incentives Smart Contract
;; Rewards water conservation behaviors, rainwater harvesting, and greywater recycling
;; Features: points-based rewards, environmental impact tracking, community benefits distribution

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-AMOUNT (err u402))
(define-constant ERR-ACTIVITY-NOT-FOUND (err u403))
(define-constant ERR-INSUFFICIENT-POINTS (err u404))
(define-constant ERR-MEMBER-NOT-FOUND (err u405))
(define-constant ERR-INVALID-ACTIVITY-TYPE (err u406))
(define-constant ERR-ALREADY-VERIFIED (err u407))
(define-constant ERR-REWARD-CLAIMED (err u408))
(define-constant ERR-INVALID-PERIOD (err u409))

;; Activity Types
(define-constant ACTIVITY-RAINWATER-HARVEST u1)
(define-constant ACTIVITY-GREYWATER-RECYCLE u2)
(define-constant ACTIVITY-WATER-SAVING u3)
(define-constant ACTIVITY-LEAK-REPAIR u4)
(define-constant ACTIVITY-EDUCATION u5)
(define-constant ACTIVITY-INSTALLATION u6)

;; Reward multipliers (points per liter saved or installed capacity)
(define-constant POINTS-PER-LITER-SAVED u10)
(define-constant POINTS-RAINWATER-INSTALL u1000)
(define-constant POINTS-GREYWATER-INSTALL u1500)
(define-constant POINTS-EDUCATION-SESSION u500)
(define-constant POINTS-LEAK-REPAIR u200)

;; Data Variables
(define-data-var total-reward-points uint u0)         ;; Total points distributed
(define-data-var total-water-saved uint u0)           ;; Total water saved in liters
(define-data-var next-activity-id uint u1)            ;; Auto-increment for activities
(define-data-var next-reward-id uint u1)              ;; Auto-increment for rewards
(define-data-var reward-pool uint u10000000)          ;; STX reward pool in microSTX
(define-data-var points-to-stx-ratio uint u100)       ;; Points to microSTX conversion
(define-data-var community-impact-score uint u0)      ;; Overall community environmental score

;; Member Conservation Profiles
(define-map ConservationProfiles
  { member-address: principal }
  {
    total-points: uint,
    water-saved: uint,
    activities-count: uint,
    rainwater-capacity: uint,
    greywater-capacity: uint,
    last-activity-block: uint,
    verification-status: uint,
    sustainability-rank: uint
  }
)

;; Conservation Activities Registry
(define-map ConservationActivities
  { activity-id: uint }
  {
    member-address: principal,
    activity-type: uint,
    description: (string-ascii 200),
    water-amount: uint,
    points-earned: uint,
    verification-status: bool,
    verifier: (optional principal),
    activity-block: uint,
    environmental-impact: uint
  }
)

;; Reward Distribution Records
(define-map RewardDistributions
  { reward-id: uint }
  {
    member-address: principal,
    points-redeemed: uint,
    stx-amount: uint,
    distribution-block: uint,
    reward-type: (string-ascii 50),
    is-claimed: bool
  }
)

;; Community Challenges
(define-map CommunityInitiatives
  { initiative-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 300),
    target-amount: uint,
    current-progress: uint,
    bonus-multiplier: uint,
    start-block: uint,
    end-block: uint,
    is-active: bool,
    participants: uint
  }
)

;; Monthly Impact Tracking
(define-map MonthlyImpact
  { month: uint, year: uint }
  {
    total-water-saved: uint,
    total-points-awarded: uint,
    active-members: uint,
    new-installations: uint,
    environmental-score: uint
  }
)

;; Installation Registry (for rainwater/greywater systems)
(define-map InstallationRegistry
  { installation-id: uint }
  {
    member-address: principal,
    installation-type: uint,
    capacity: uint,
    installation-date: uint,
    efficiency-rating: uint,
    maintenance-score: uint,
    certification-status: bool
  }
)

;; Educational Programs
(define-map EducationalPrograms
  { program-id: uint }
  {
    instructor: principal,
    title: (string-ascii 100),
    participants: uint,
    impact-score: uint,
    completion-rate: uint,
    program-block: uint
  }
)

;; Read-only functions

(define-read-only (get-conservation-profile (member-address principal))
  (default-to
    {
      total-points: u0,
      water-saved: u0,
      activities-count: u0,
      rainwater-capacity: u0,
      greywater-capacity: u0,
      last-activity-block: u0,
      verification-status: u0,
      sustainability-rank: u0
    }
    (map-get? ConservationProfiles { member-address: member-address })
  )
)

(define-read-only (get-activity (activity-id uint))
  (map-get? ConservationActivities { activity-id: activity-id })
)

(define-read-only (get-reward-distribution (reward-id uint))
  (map-get? RewardDistributions { reward-id: reward-id })
)

(define-read-only (get-community-stats)
  {
    total-points-distributed: (var-get total-reward-points),
    total-water-saved: (var-get total-water-saved),
    community-impact-score: (var-get community-impact-score),
    reward-pool-balance: (var-get reward-pool),
    points-to-stx-ratio: (var-get points-to-stx-ratio)
  }
)

(define-read-only (calculate-points-for-activity (activity-type uint) (amount uint))
  (if (is-eq activity-type ACTIVITY-RAINWATER-HARVEST)
      (* amount POINTS-PER-LITER-SAVED)
      (if (is-eq activity-type ACTIVITY-GREYWATER-RECYCLE)
          (* amount POINTS-PER-LITER-SAVED)
          (if (is-eq activity-type ACTIVITY-WATER-SAVING)
              (* amount POINTS-PER-LITER-SAVED)
              (if (is-eq activity-type ACTIVITY-LEAK-REPAIR)
                  POINTS-LEAK-REPAIR
                  (if (is-eq activity-type ACTIVITY-EDUCATION)
                      POINTS-EDUCATION-SESSION
                      (if (is-eq activity-type ACTIVITY-INSTALLATION)
                          (if (> amount u1000) POINTS-GREYWATER-INSTALL POINTS-RAINWATER-INSTALL)
                          u0))))))
)

(define-read-only (get-member-sustainability-rank (member-address principal))
  (let (
    (profile (get-conservation-profile member-address))
    (points (get total-points profile))
    (water-saved (get water-saved profile))
  )
    (if (>= points u10000) u5        ;; Champion
        (if (>= points u5000) u4     ;; Expert
            (if (>= points u2000) u3  ;; Advanced
                (if (>= points u500) u2  ;; Intermediate
                    u1))))           ;; Beginner
  )
)

(define-read-only (get-monthly-impact (month uint) (year uint))
  (default-to
    {
      total-water-saved: u0,
      total-points-awarded: u0,
      active-members: u0,
      new-installations: u0,
      environmental-score: u0
    }
    (map-get? MonthlyImpact { month: month, year: year })
  )
)

(define-read-only (estimate-stx-reward (points uint))
  (* points (var-get points-to-stx-ratio))
)

;; Public functions

(define-public (register-conservation-activity 
    (activity-type uint) 
    (description (string-ascii 200)) 
    (water-amount uint))
  (let (
    (activity-id (var-get next-activity-id))
    (caller tx-sender)
    (points-earned (calculate-points-for-activity activity-type water-amount))
    (current-profile (get-conservation-profile caller))
  )
    (asserts! (<= activity-type ACTIVITY-INSTALLATION) ERR-INVALID-ACTIVITY-TYPE)
    (asserts! (>= activity-type ACTIVITY-RAINWATER-HARVEST) ERR-INVALID-ACTIVITY-TYPE)
    (asserts! (> points-earned u0) ERR-INVALID-AMOUNT)
    
    ;; Record the conservation activity
    (map-set ConservationActivities
      { activity-id: activity-id }
      {
        member-address: caller,
        activity-type: activity-type,
        description: description,
        water-amount: water-amount,
        points-earned: points-earned,
        verification-status: false,
        verifier: none,
        activity-block: stacks-block-height,
        environmental-impact: (calculate-environmental-impact activity-type water-amount)
      }
    )
    
    ;; Update member's conservation profile (pending verification)
    (map-set ConservationProfiles
      { member-address: caller }
      {
        total-points: (get total-points current-profile),
        water-saved: (get water-saved current-profile),
        activities-count: (+ (get activities-count current-profile) u1),
        rainwater-capacity: (get rainwater-capacity current-profile),
        greywater-capacity: (get greywater-capacity current-profile),
        last-activity-block: stacks-block-height,
        verification-status: (get verification-status current-profile),
        sustainability-rank: (get sustainability-rank current-profile)
      }
    )
    
    (var-set next-activity-id (+ activity-id u1))
    (ok activity-id)
  )
)

(define-public (verify-conservation-activity (activity-id uint))
  (let (
    (activity-data (unwrap! (map-get? ConservationActivities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
    (member-address (get member-address activity-data))
    (current-profile (get-conservation-profile member-address))
    (points-to-award (get points-earned activity-data))
    (water-saved (get water-amount activity-data))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) 
                  (is-authorized-verifier tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get verification-status activity-data)) ERR-ALREADY-VERIFIED)
    
    ;; Update activity as verified
    (map-set ConservationActivities
      { activity-id: activity-id }
      (merge activity-data {
        verification-status: true,
        verifier: (some tx-sender)
      })
    )
    
    ;; Award points to member
    (map-set ConservationProfiles
      { member-address: member-address }
      {
        total-points: (+ (get total-points current-profile) points-to-award),
        water-saved: (+ (get water-saved current-profile) water-saved),
        activities-count: (get activities-count current-profile),
        rainwater-capacity: (get rainwater-capacity current-profile),
        greywater-capacity: (get greywater-capacity current-profile),
        last-activity-block: (get last-activity-block current-profile),
        verification-status: u1,
        sustainability-rank: (get-member-sustainability-rank member-address)
      }
    )
    
    ;; Update global statistics
    (var-set total-reward-points (+ (var-get total-reward-points) points-to-award))
    (var-set total-water-saved (+ (var-get total-water-saved) water-saved))
    (update-community-impact-score)
    
    (ok true)
  )
)

(define-public (claim-stx-reward (points-to-redeem uint))
  (let (
    (caller tx-sender)
    (current-profile (get-conservation-profile caller))
    (available-points (get total-points current-profile))
    (stx-amount (estimate-stx-reward points-to-redeem))
    (reward-id (var-get next-reward-id))
  )
    (asserts! (>= available-points points-to-redeem) ERR-INSUFFICIENT-POINTS)
    (asserts! (>= (var-get reward-pool) stx-amount) (err u410))
    (asserts! (> points-to-redeem u0) ERR-INVALID-AMOUNT)
    
    ;; Record reward distribution
    (map-set RewardDistributions
      { reward-id: reward-id }
      {
        member-address: caller,
        points-redeemed: points-to-redeem,
        stx-amount: stx-amount,
        distribution-block: stacks-block-height,
        reward-type: "points-to-stx",
        is-claimed: true
      }
    )
    
    ;; Update member profile
    (map-set ConservationProfiles
      { member-address: caller }
      (merge current-profile {
        total-points: (- available-points points-to-redeem)
      })
    )
    
    ;; Update reward pool
    (var-set reward-pool (- (var-get reward-pool) stx-amount))
    (var-set next-reward-id (+ reward-id u1))
    
    ;; In a real implementation, this would transfer STX to the member
    (ok stx-amount)
  )
)

(define-public (register-installation 
    (installation-type uint) 
    (capacity uint) 
    (efficiency-rating uint))
  (let (
    (caller tx-sender)
    (current-profile (get-conservation-profile caller))
    (bonus-points (if (is-eq installation-type ACTIVITY-RAINWATER-HARVEST)
                     POINTS-RAINWATER-INSTALL
                     POINTS-GREYWATER-INSTALL))
  )
    (asserts! (or (is-eq installation-type ACTIVITY-RAINWATER-HARVEST)
                  (is-eq installation-type ACTIVITY-GREYWATER-RECYCLE)) ERR-INVALID-ACTIVITY-TYPE)
    (asserts! (> capacity u0) ERR-INVALID-AMOUNT)
    (asserts! (<= efficiency-rating u100) ERR-INVALID-AMOUNT)
    
    ;; Update member profile with installation
    (map-set ConservationProfiles
      { member-address: caller }
      (merge current-profile {
        total-points: (+ (get total-points current-profile) bonus-points),
        rainwater-capacity: (if (is-eq installation-type ACTIVITY-RAINWATER-HARVEST)
                              (+ (get rainwater-capacity current-profile) capacity)
                              (get rainwater-capacity current-profile)),
        greywater-capacity: (if (is-eq installation-type ACTIVITY-GREYWATER-RECYCLE)
                              (+ (get greywater-capacity current-profile) capacity)
                              (get greywater-capacity current-profile)),
        sustainability-rank: (get-member-sustainability-rank caller)
      })
    )
    
    ;; Update global stats
    (var-set total-reward-points (+ (var-get total-reward-points) bonus-points))
    (update-community-impact-score)
    
    (ok true)
  )
)

(define-public (create-community-initiative 
    (title (string-ascii 100)) 
    (description (string-ascii 300)) 
    (target-amount uint) 
    (duration-blocks uint) 
    (bonus-multiplier uint))
  (let (
    (initiative-id (var-get next-activity-id))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> target-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> duration-blocks u0) ERR-INVALID-AMOUNT)
    (asserts! (<= bonus-multiplier u300) ERR-INVALID-AMOUNT) ;; Max 3x multiplier
    
    (map-set CommunityInitiatives
      { initiative-id: initiative-id }
      {
        title: title,
        description: description,
        target-amount: target-amount,
        current-progress: u0,
        bonus-multiplier: bonus-multiplier,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        is-active: true,
        participants: u0
      }
    )
    
    (ok initiative-id)
  )
)

(define-public (update-reward-pool (additional-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set reward-pool (+ (var-get reward-pool) additional-amount))
    (ok true)
  )
)

(define-public (update-points-ratio (new-ratio uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> new-ratio u0) ERR-INVALID-AMOUNT)
    (var-set points-to-stx-ratio new-ratio)
    (ok true)
  )
)

;; Private functions

(define-private (is-authorized-verifier (address principal))
  ;; In a real implementation, this would check a list of authorized verifiers
  (is-eq address CONTRACT-OWNER)
)

(define-private (calculate-environmental-impact (activity-type uint) (amount uint))
  ;; Calculate environmental impact score based on activity
  (if (is-eq activity-type ACTIVITY-RAINWATER-HARVEST)
      (* amount u5)  ;; High impact for rainwater harvesting
      (if (is-eq activity-type ACTIVITY-GREYWATER-RECYCLE)
          (* amount u4)  ;; Good impact for greywater recycling
          (if (is-eq activity-type ACTIVITY-WATER-SAVING)
              (* amount u3)  ;; Moderate impact for water saving
              (if (is-eq activity-type ACTIVITY-INSTALLATION)
                  (* amount u6)  ;; Very high impact for installations
                  u1))))  ;; Base impact for other activities
)

(define-private (update-community-impact-score)
  (let (
    (total-saved (var-get total-water-saved))
    (total-points (var-get total-reward-points))
    (impact-factor (/ (+ total-saved total-points) u100))
  )
    (var-set community-impact-score impact-factor)
  )
)

(define-private (update-monthly-impact (month uint) (year uint) (water-saved uint) (points-awarded uint))
  (let (
    (current-impact (get-monthly-impact month year))
  )
    (map-set MonthlyImpact
      { month: month, year: year }
      {
        total-water-saved: (+ (get total-water-saved current-impact) water-saved),
        total-points-awarded: (+ (get total-points-awarded current-impact) points-awarded),
        active-members: (+ (get active-members current-impact) u1),
        new-installations: (get new-installations current-impact),
        environmental-score: (calculate-environmental-impact u1 water-saved)
      }
    )
  )
)

;; title: conservation-incentives
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

