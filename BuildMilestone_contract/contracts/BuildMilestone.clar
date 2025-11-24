;; title: BuildMilestone
;; version: 1.0.0
;; summary: Construction project escrow with multi-signature milestone verification
;; description: A robust escrow system for construction projects that releases tokenized funds
;;              upon milestone completion with multi-signature approval from designated verifiers

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-MILESTONE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-ALREADY-VERIFIED (err u105))
(define-constant ERR-NOT-VERIFIER (err u106))
(define-constant ERR-MILESTONE-NOT-COMPLETE (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-TRANSFER-FAILED (err u109))
(define-constant ERR-PROJECT-EXISTS (err u110))
(define-constant ERR-INVALID-THRESHOLD (err u111))

;; Project status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-CANCELLED u3)

;; Milestone status constants
(define-constant MILESTONE-PENDING u1)
(define-constant MILESTONE-IN-PROGRESS u2)
(define-constant MILESTONE-SUBMITTED u3)
(define-constant MILESTONE-APPROVED u4)
(define-constant MILESTONE-PAID u5)

;; data vars
(define-data-var project-nonce uint u0)

;; data maps

;; Project information
(define-map projects
    { project-id: uint }
    {
        client: principal,
        contractor: principal,
        total-budget: uint,
        escrowed-amount: uint,
        released-amount: uint,
        milestone-count: uint,
        status: uint,
        created-at: uint,
        verification-threshold: uint
    }
)

;; Milestone information
(define-map milestones
    { project-id: uint, milestone-id: uint }
    {
        description: (string-ascii 256),
        amount: uint,
        status: uint,
        verification-count: uint,
        deadline: uint
    }
)

;; Verifiers for a project
(define-map project-verifiers
    { project-id: uint, verifier: principal }
    { is-active: bool }
)

;; Track which verifier has verified which milestone
(define-map milestone-verifications
    { project-id: uint, milestone-id: uint, verifier: principal }
    { verified: bool, verified-at: uint }
)

;; Count of verifiers per project
(define-map verifier-count
    { project-id: uint }
    { count: uint }
)

;; public functions

;; Create a new construction project
(define-public (create-project
    (contractor principal)
    (total-budget uint)
    (verification-threshold uint))
    (let
        (
            (project-id (+ (var-get project-nonce) u1))
        )
        ;; Validate inputs
        (asserts! (> total-budget u0) ERR-INVALID-AMOUNT)
        (asserts! (> verification-threshold u0) ERR-INVALID-THRESHOLD)

        ;; Create the project
        (map-set projects
            { project-id: project-id }
            {
                client: tx-sender,
                contractor: contractor,
                total-budget: total-budget,
                escrowed-amount: u0,
                released-amount: u0,
                milestone-count: u0,
                status: STATUS-ACTIVE,
                created-at: stacks-block-height,
                verification-threshold: verification-threshold
            }
        )

        ;; Initialize verifier count
        (map-set verifier-count
            { project-id: project-id }
            { count: u0 }
        )

        ;; Update nonce
        (var-set project-nonce project-id)

        (ok project-id)
    )
)

;; Fund the escrow for a project
(define-public (fund-escrow (project-id uint) (amount uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (current-escrowed (get escrowed-amount project))
        )
        ;; Only client can fund
        (asserts! (is-eq tx-sender (get client project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; Amount must be positive
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update escrowed amount
        (map-set projects
            { project-id: project-id }
            (merge project { escrowed-amount: (+ current-escrowed amount) })
        )

        (ok true)
    )
)

;; Add a verifier to a project
(define-public (add-verifier (project-id uint) (verifier principal))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (current-count (default-to { count: u0 } (map-get? verifier-count { project-id: project-id })))
        )
        ;; Only client can add verifiers
        (asserts! (is-eq tx-sender (get client project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Add verifier
        (map-set project-verifiers
            { project-id: project-id, verifier: verifier }
            { is-active: true }
        )

        ;; Update verifier count
        (map-set verifier-count
            { project-id: project-id }
            { count: (+ (get count current-count) u1) }
        )

        (ok true)
    )
)

;; Remove a verifier from a project
(define-public (remove-verifier (project-id uint) (verifier principal))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (verifier-data (unwrap! (map-get? project-verifiers { project-id: project-id, verifier: verifier }) ERR-NOT-VERIFIER))
            (current-count (default-to { count: u0 } (map-get? verifier-count { project-id: project-id })))
        )
        ;; Only client can remove verifiers
        (asserts! (is-eq tx-sender (get client project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Deactivate verifier
        (map-set project-verifiers
            { project-id: project-id, verifier: verifier }
            { is-active: false }
        )

        ;; Update verifier count
        (map-set verifier-count
            { project-id: project-id }
            { count: (- (get count current-count) u1) }
        )

        (ok true)
    )
)

;; Add a milestone to a project
(define-public (add-milestone
    (project-id uint)
    (description (string-ascii 256))
    (amount uint)
    (deadline uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (milestone-id (+ (get milestone-count project) u1))
        )
        ;; Only client can add milestones
        (asserts! (is-eq tx-sender (get client project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; Amount must be positive
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Create milestone
        (map-set milestones
            { project-id: project-id, milestone-id: milestone-id }
            {
                description: description,
                amount: amount,
                status: MILESTONE-PENDING,
                verification-count: u0,
                deadline: deadline
            }
        )

        ;; Update project milestone count
        (map-set projects
            { project-id: project-id }
            (merge project { milestone-count: milestone-id })
        )

        (ok milestone-id)
    )
)

;; Contractor starts working on a milestone
(define-public (start-milestone (project-id uint) (milestone-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
        )
        ;; Only contractor can start milestone
        (asserts! (is-eq tx-sender (get contractor project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; Milestone must be pending
        (asserts! (is-eq (get status milestone) MILESTONE-PENDING) ERR-INVALID-STATUS)

        ;; Update milestone status
        (map-set milestones
            { project-id: project-id, milestone-id: milestone-id }
            (merge milestone { status: MILESTONE-IN-PROGRESS })
        )

        (ok true)
    )
)

;; Contractor submits milestone for verification
(define-public (submit-milestone (project-id uint) (milestone-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
        )
        ;; Only contractor can submit
        (asserts! (is-eq tx-sender (get contractor project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; Milestone must be in progress
        (asserts! (is-eq (get status milestone) MILESTONE-IN-PROGRESS) ERR-INVALID-STATUS)

        ;; Update milestone status
        (map-set milestones
            { project-id: project-id, milestone-id: milestone-id }
            (merge milestone { status: MILESTONE-SUBMITTED })
        )

        (ok true)
    )
)

;; Verifier approves a milestone
(define-public (verify-milestone (project-id uint) (milestone-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
            (verifier-data (unwrap! (map-get? project-verifiers { project-id: project-id, verifier: tx-sender }) ERR-NOT-VERIFIER))
            (verification-key { project-id: project-id, milestone-id: milestone-id, verifier: tx-sender })
            (already-verified (default-to { verified: false, verified-at: u0 } (map-get? milestone-verifications verification-key)))
            (new-verification-count (+ (get verification-count milestone) u1))
        )
        ;; Verifier must be active
        (asserts! (get is-active verifier-data) ERR-NOT-VERIFIER)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; Milestone must be submitted
        (asserts! (is-eq (get status milestone) MILESTONE-SUBMITTED) ERR-INVALID-STATUS)
        ;; Must not have already verified
        (asserts! (not (get verified already-verified)) ERR-ALREADY-VERIFIED)

        ;; Record verification
        (map-set milestone-verifications
            verification-key
            { verified: true, verified-at: stacks-block-height }
        )

        ;; Update verification count and potentially approve
        (if (>= new-verification-count (get verification-threshold project))
            ;; Threshold met - approve milestone
            (map-set milestones
                { project-id: project-id, milestone-id: milestone-id }
                (merge milestone {
                    status: MILESTONE-APPROVED,
                    verification-count: new-verification-count
                })
            )
            ;; Threshold not met - just increment count
            (map-set milestones
                { project-id: project-id, milestone-id: milestone-id }
                (merge milestone { verification-count: new-verification-count })
            )
        )

        (ok new-verification-count)
    )
)

;; Release funds for an approved milestone
(define-public (release-milestone-funds (project-id uint) (milestone-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
            (amount (get amount milestone))
            (contractor (get contractor project))
        )
        ;; Only client can release funds
        (asserts! (is-eq tx-sender (get client project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; Milestone must be approved
        (asserts! (is-eq (get status milestone) MILESTONE-APPROVED) ERR-MILESTONE-NOT-COMPLETE)
        ;; Must have sufficient escrowed funds
        (asserts! (>= (get escrowed-amount project) amount) ERR-INSUFFICIENT-FUNDS)

        ;; Transfer funds to contractor
        (try! (as-contract (stx-transfer? amount tx-sender contractor)))

        ;; Update milestone status
        (map-set milestones
            { project-id: project-id, milestone-id: milestone-id }
            (merge milestone { status: MILESTONE-PAID })
        )

        ;; Update project amounts
        (map-set projects
            { project-id: project-id }
            (merge project {
                escrowed-amount: (- (get escrowed-amount project) amount),
                released-amount: (+ (get released-amount project) amount)
            })
        )

        (ok amount)
    )
)

;; Complete the project
(define-public (complete-project (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
        )
        ;; Only client can complete project
        (asserts! (is-eq tx-sender (get client project)) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Update project status
        (map-set projects
            { project-id: project-id }
            (merge project { status: STATUS-COMPLETED })
        )

        (ok true)
    )
)

;; Cancel project and refund remaining escrow
(define-public (cancel-project (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
            (remaining-escrow (get escrowed-amount project))
            (client (get client project))
        )
        ;; Only client can cancel
        (asserts! (is-eq tx-sender client) ERR-NOT-AUTHORIZED)
        ;; Project must be active
        (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Refund remaining escrow if any
        (if (> remaining-escrow u0)
            (try! (as-contract (stx-transfer? remaining-escrow tx-sender client)))
            true
        )

        ;; Update project status
        (map-set projects
            { project-id: project-id }
            (merge project {
                status: STATUS-CANCELLED,
                escrowed-amount: u0
            })
        )

        (ok remaining-escrow)
    )
)

;; read only functions

;; Get project details
(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

;; Get milestone details
(define-read-only (get-milestone (project-id uint) (milestone-id uint))
    (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

;; Check if a principal is a verifier for a project
(define-read-only (is-verifier (project-id uint) (verifier principal))
    (match (map-get? project-verifiers { project-id: project-id, verifier: verifier })
        verifier-data (get is-active verifier-data)
        false
    )
)

;; Get verification status for a milestone by a specific verifier
(define-read-only (get-verification (project-id uint) (milestone-id uint) (verifier principal))
    (map-get? milestone-verifications { project-id: project-id, milestone-id: milestone-id, verifier: verifier })
)

;; Get the number of verifiers for a project
(define-read-only (get-verifier-count (project-id uint))
    (default-to { count: u0 } (map-get? verifier-count { project-id: project-id }))
)

;; Get the current project nonce
(define-read-only (get-project-nonce)
    (var-get project-nonce)
)

;; Check if milestone has reached verification threshold
(define-read-only (is-milestone-fully-verified (project-id uint) (milestone-id uint))
    (match (map-get? projects { project-id: project-id })
        project (match (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
            milestone (>= (get verification-count milestone) (get verification-threshold project))
            false
        )
        false
    )
)

;; Get project escrow balance
(define-read-only (get-escrow-balance (project-id uint))
    (match (map-get? projects { project-id: project-id })
        project (ok (get escrowed-amount project))
        ERR-PROJECT-NOT-FOUND
    )
)

;; private functions
;;
