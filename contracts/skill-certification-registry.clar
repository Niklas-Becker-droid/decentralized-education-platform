;; title: skill-certification-registry
;; version: 1.0.0
;; summary: Issues tamper-proof educational certificates and skill badges
;; description: Manages competency-based assessment protocols, handles peer review and validation systems,
;;              and maintains learner progress tracking with portfolio development tools.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_ASSESSMENT (err u103))
(define-constant ERR_INSUFFICIENT_VALIDATORS (err u104))

;; Certification levels
(define-constant CERT_LEVEL_BEGINNER u1)
(define-constant CERT_LEVEL_INTERMEDIATE u2)
(define-constant CERT_LEVEL_ADVANCED u3)
(define-constant CERT_LEVEL_EXPERT u4)

;; Assessment status
(define-constant STATUS_PENDING u1)
(define-constant STATUS_IN_REVIEW u2)
(define-constant STATUS_VALIDATED u3)
(define-constant STATUS_ISSUED u4)
(define-constant STATUS_REJECTED u5)

;; Data Variables
(define-data-var total-educators uint u0)
(define-data-var total-learners uint u0)
(define-data-var total-courses uint u0)
(define-data-var total-certifications uint u0)
(define-data-var total-validators uint u0)

;; Data Maps

;; Educators
(define-map educators
  principal
  {
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    registered-at: uint,
    courses-created: uint,
    reputation-score: uint,
    verified: bool,
    active: bool
  }
)

;; Learners
(define-map learners
  principal
  {
    name: (string-ascii 100),
    registered-at: uint,
    certifications-earned: uint,
    total-skills: uint,
    portfolio-hash: (buff 32),
    active: bool
  }
)

;; Courses
(define-map courses
  uint
  {
    course-id: uint,
    educator: principal,
    course-name: (string-ascii 100),
    skill-category: (string-ascii 50),
    certification-level: uint,
    content-hash: (buff 32),
    created-at: uint,
    total-completions: uint,
    active: bool
  }
)

;; Certifications
(define-map certifications
  uint
  {
    certification-id: uint,
    learner: principal,
    course-id: uint,
    educator: principal,
    certification-hash: (buff 32),
    issued-at: uint,
    skill-name: (string-ascii 100),
    competency-level: uint,
    validation-count: uint,
    revoked: bool
  }
)

;; Assessments
(define-map assessments
  uint
  {
    assessment-id: uint,
    learner: principal,
    course-id: uint,
    submitted-at: uint,
    work-hash: (buff 32),
    status: uint,
    score: uint,
    peer-reviews: uint
  }
)

;; Validators (peer reviewers)
(define-map validators
  principal
  {
    registered-at: uint,
    validations-completed: uint,
    accuracy-score: uint,
    active: bool
  }
)

;; Validation records
(define-map validations
  { assessment-id: uint, validator: principal }
  {
    validated-at: uint,
    approved: bool,
    feedback: (string-ascii 200),
    competency-score: uint
  }
)

;; Learner portfolios
(define-map portfolio-entries
  { learner: principal, entry-id: uint }
  {
    certification-id: uint,
    skill-name: (string-ascii 100),
    added-at: uint,
    public: bool
  }
)

;; Course enrollments
(define-map enrollments
  { learner: principal, course-id: uint }
  {
    enrolled-at: uint,
    progress: uint,
    completed: bool,
    assessment-submitted: bool
  }
)

;; Counters
(define-data-var assessment-counter uint u0)
(define-data-var portfolio-entry-counter uint u0)

;; Public Functions

;; Register as educator
(define-public (register-educator (name (string-ascii 100)) (specialization (string-ascii 100)))
  (let
    (
      (educator tx-sender)
    )
    (asserts! (is-none (map-get? educators educator)) ERR_ALREADY_EXISTS)
    (map-set educators educator {
      name: name,
      specialization: specialization,
      registered-at: burn-block-height,
      courses-created: u0,
      reputation-score: u50,
      verified: false,
      active: true
    })
    (var-set total-educators (+ (var-get total-educators) u1))
    (ok true)
  )
)

;; Register as learner
(define-public (register-learner (name (string-ascii 100)) (portfolio-hash (buff 32)))
  (let
    (
      (learner tx-sender)
    )
    (asserts! (is-none (map-get? learners learner)) ERR_ALREADY_EXISTS)
    (map-set learners learner {
      name: name,
      registered-at: burn-block-height,
      certifications-earned: u0,
      total-skills: u0,
      portfolio-hash: portfolio-hash,
      active: true
    })
    (var-set total-learners (+ (var-get total-learners) u1))
    (ok true)
  )
)

;; Create course
(define-public (create-course
    (course-name (string-ascii 100))
    (skill-category (string-ascii 50))
    (certification-level uint)
    (content-hash (buff 32))
  )
  (let
    (
      (educator tx-sender)
      (educator-data (unwrap! (map-get? educators educator) ERR_UNAUTHORIZED))
      (course-id (+ (var-get total-courses) u1))
    )
    (asserts! (get active educator-data) ERR_UNAUTHORIZED)
    (map-set courses course-id {
      course-id: course-id,
      educator: educator,
      course-name: course-name,
      skill-category: skill-category,
      certification-level: certification-level,
      content-hash: content-hash,
      created-at: burn-block-height,
      total-completions: u0,
      active: true
    })
    (map-set educators educator
      (merge educator-data {
        courses-created: (+ (get courses-created educator-data) u1)
      })
    )
    (var-set total-courses course-id)
    (ok course-id)
  )
)

;; Enroll in course
(define-public (enroll-in-course (course-id uint))
  (let
    (
      (learner tx-sender)
      (course (unwrap! (map-get? courses course-id) ERR_NOT_FOUND))
    )
    (asserts! (is-some (map-get? learners learner)) ERR_UNAUTHORIZED)
    (asserts! (get active course) ERR_NOT_FOUND)
    (map-set enrollments { learner: learner, course-id: course-id } {
      enrolled-at: burn-block-height,
      progress: u0,
      completed: false,
      assessment-submitted: false
    })
    (ok true)
  )
)

;; Submit assessment
(define-public (submit-assessment (course-id uint) (work-hash (buff 32)))
  (let
    (
      (learner tx-sender)
      (enrollment (unwrap! (map-get? enrollments { learner: learner, course-id: course-id }) ERR_NOT_FOUND))
      (assessment-id (+ (var-get assessment-counter) u1))
    )
    (map-set assessments assessment-id {
      assessment-id: assessment-id,
      learner: learner,
      course-id: course-id,
      submitted-at: burn-block-height,
      work-hash: work-hash,
      status: STATUS_PENDING,
      score: u0,
      peer-reviews: u0
    })
    (map-set enrollments { learner: learner, course-id: course-id }
      (merge enrollment { assessment-submitted: true })
    )
    (var-set assessment-counter assessment-id)
    (ok assessment-id)
  )
)

;; Register as validator
(define-public (register-validator)
  (let
    (
      (validator tx-sender)
    )
    (asserts! (is-none (map-get? validators validator)) ERR_ALREADY_EXISTS)
    (map-set validators validator {
      registered-at: burn-block-height,
      validations-completed: u0,
      accuracy-score: u100,
      active: true
    })
    (var-set total-validators (+ (var-get total-validators) u1))
    (ok true)
  )
)

;; Validate assessment (peer review)
(define-public (validate-assessment
    (assessment-id uint)
    (approved bool)
    (feedback (string-ascii 200))
    (competency-score uint)
  )
  (let
    (
      (validator tx-sender)
      (validator-data (unwrap! (map-get? validators validator) ERR_UNAUTHORIZED))
      (assessment (unwrap! (map-get? assessments assessment-id) ERR_NOT_FOUND))
    )
    (asserts! (get active validator-data) ERR_UNAUTHORIZED)
    (map-set validations { assessment-id: assessment-id, validator: validator } {
      validated-at: burn-block-height,
      approved: approved,
      feedback: feedback,
      competency-score: competency-score
    })
    (map-set assessments assessment-id
      (merge assessment {
        status: STATUS_IN_REVIEW,
        peer-reviews: (+ (get peer-reviews assessment) u1),
        score: (+ (get score assessment) competency-score)
      })
    )
    (map-set validators validator
      (merge validator-data {
        validations-completed: (+ (get validations-completed validator-data) u1)
      })
    )
    (ok true)
  )
)

;; Issue certification
(define-public (issue-certification (assessment-id uint))
  (let
    (
      (assessment (unwrap! (map-get? assessments assessment-id) ERR_NOT_FOUND))
      (course (unwrap! (map-get? courses (get course-id assessment)) ERR_NOT_FOUND))
      (educator (get educator course))
      (learner (get learner assessment))
      (learner-data (unwrap! (map-get? learners learner) ERR_NOT_FOUND))
      (certification-id (+ (var-get total-certifications) u1))
    )
    (asserts! (is-eq tx-sender educator) ERR_UNAUTHORIZED)
    (asserts! (>= (get peer-reviews assessment) u2) ERR_INSUFFICIENT_VALIDATORS)
    (asserts! (is-eq (get status assessment) STATUS_IN_REVIEW) ERR_INVALID_ASSESSMENT)
    
    (let
      (
        (avg-score (/ (get score assessment) (get peer-reviews assessment)))
        (cert-hash 0x0000000000000000000000000000000000000000000000000000000000000000)
      )
      (map-set certifications certification-id {
        certification-id: certification-id,
        learner: learner,
        course-id: (get course-id assessment),
        educator: educator,
        certification-hash: cert-hash,
        issued-at: burn-block-height,
        skill-name: (get course-name course),
        competency-level: avg-score,
        validation-count: (get peer-reviews assessment),
        revoked: false
      })
      (map-set assessments assessment-id
        (merge assessment { status: STATUS_ISSUED })
      )
      (map-set learners learner
        (merge learner-data {
          certifications-earned: (+ (get certifications-earned learner-data) u1),
          total-skills: (+ (get total-skills learner-data) u1)
        })
      )
      (map-set enrollments { learner: learner, course-id: (get course-id assessment) }
        (merge (unwrap-panic (map-get? enrollments { learner: learner, course-id: (get course-id assessment) }))
          { completed: true, progress: u100 })
      )
      (var-set total-certifications certification-id)
      (ok certification-id)
    )
  )
)

;; Add certification to portfolio
(define-public (add-to-portfolio (certification-id uint) (public bool))
  (let
    (
      (learner tx-sender)
      (certification (unwrap! (map-get? certifications certification-id) ERR_NOT_FOUND))
      (entry-id (+ (var-get portfolio-entry-counter) u1))
    )
    (asserts! (is-eq (get learner certification) learner) ERR_UNAUTHORIZED)
    (map-set portfolio-entries { learner: learner, entry-id: entry-id } {
      certification-id: certification-id,
      skill-name: (get skill-name certification),
      added-at: burn-block-height,
      public: public
    })
    (var-set portfolio-entry-counter entry-id)
    (ok entry-id)
  )
)

;; Read-only Functions

(define-read-only (get-educator (educator principal))
  (ok (map-get? educators educator))
)

(define-read-only (get-learner (learner principal))
  (ok (map-get? learners learner))
)

(define-read-only (get-course (course-id uint))
  (ok (map-get? courses course-id))
)

(define-read-only (get-certification (certification-id uint))
  (ok (map-get? certifications certification-id))
)

(define-read-only (get-assessment (assessment-id uint))
  (ok (map-get? assessments assessment-id))
)

(define-read-only (get-enrollment (learner principal) (course-id uint))
  (ok (map-get? enrollments { learner: learner, course-id: course-id }))
)

(define-read-only (get-validation (assessment-id uint) (validator principal))
  (ok (map-get? validations { assessment-id: assessment-id, validator: validator }))
)

(define-read-only (get-portfolio-entry (learner principal) (entry-id uint))
  (ok (map-get? portfolio-entries { learner: learner, entry-id: entry-id }))
)

(define-read-only (get-statistics)
  (ok {
    total-educators: (var-get total-educators),
    total-learners: (var-get total-learners),
    total-courses: (var-get total-courses),
    total-certifications: (var-get total-certifications),
    total-validators: (var-get total-validators)
  })
)
