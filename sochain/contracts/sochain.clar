;; Decentralized Social Media Platform - Optimized & Fixed Version
;; A censorship-resistant social platform with core features

;; ===== DATA STRUCTURES =====

;; User profiles
(define-map user-profiles
  { user-id: (string-ascii 64) }
  {
    principal: principal,
    username: (string-utf8 32),
    display-name: (string-utf8 64),
    bio: (string-utf8 256),
    avatar-url: (optional (string-utf8 256)),
    created-at: uint,
    follower-count: uint,
    following-count: uint,
    post-count: uint,
    verification-level: uint,
    moderation-status: (string-ascii 16),
    tip-enabled: bool,
    total-tips-received: uint
  }
)

;; User follows
(define-map follows
  { follower: (string-ascii 64), following: (string-ascii 64) }
  { created-at: uint }
)

;; Content posts
(define-map posts
  { post-id: uint }
  {
    author: (string-ascii 64),
    content-hash: (buff 32),
    content: (string-utf8 1024),
    created-at: uint,
    parent-post-id: (optional uint),
    like-count: uint,
    reply-count: uint,
    visibility: (string-ascii 16),
    is-premium: bool,
    monetization-enabled: bool,
    tips-received: uint,
    moderation-status: (string-ascii 16)
  }
)

;; Post interactions
(define-map post-interactions
  { post-id: uint, user-id: (string-ascii 64) }
  {
    liked: bool,
    bookmarked: bool,
    interacted-at: uint
  }
)

;; Notifications
(define-map notifications
  { notification-id: uint }
  {
    recipient: (string-ascii 64),
    sender: (optional (string-ascii 64)),
    notification-type: (string-ascii 16),
    related-post-id: (optional uint),
    created-at: uint,
    read: bool,
    content: (string-utf8 256)
  }
)

;; ===== VARIABLES =====

(define-data-var next-post-id uint u1)
(define-data-var next-notification-id uint u1)
(define-data-var platform-fee-percentage uint u200) ;; 2%
(define-data-var fee-recipient principal tx-sender)
(define-data-var max-post-length uint u1024)
(define-data-var min-tip-amount uint u1000000) ;; 1 STX minimum

;; ===== CONSTANTS =====

(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-FORBIDDEN (err u403))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant ERR-INVALID-AMOUNT (err u422))

(define-constant MAX-USERNAME-LENGTH u32)
(define-constant MIN-USERNAME-LENGTH u3)
(define-constant MAX-USER-ID-LENGTH u64)
(define-constant MIN-USER-ID-LENGTH u3)
(define-constant MAX-BIO-LENGTH u256)
(define-constant MAX-DISPLAY-NAME-LENGTH u64)
(define-constant MAX-NOTIFICATION-CONTENT-LENGTH u256)

;; ===== VALIDATION FUNCTIONS =====

(define-private (is-valid-user-id (user-id (string-ascii 64)))
  (and 
    (>= (len user-id) MIN-USER-ID-LENGTH) 
    (<= (len user-id) MAX-USER-ID-LENGTH)
    (> (len user-id) u0)
  )
)

(define-private (is-valid-username (username (string-utf8 32)))
  (and 
    (>= (len username) MIN-USERNAME-LENGTH) 
    (<= (len username) MAX-USERNAME-LENGTH)
    (> (len username) u0)
  )
)

(define-private (is-valid-display-name (display-name (string-utf8 64)))
  (and 
    (> (len display-name) u0)
    (<= (len display-name) MAX-DISPLAY-NAME-LENGTH)
  )
)

(define-private (is-valid-bio (bio (string-utf8 256)))
  (<= (len bio) MAX-BIO-LENGTH)
)

(define-private (is-valid-visibility (visibility (string-ascii 16)))
  (or (is-eq visibility "public")
      (or (is-eq visibility "followers")
          (is-eq visibility "private")))
)

(define-private (is-valid-moderation-status (status (string-ascii 16)))
  (or (is-eq status "active")
      (or (is-eq status "suspended")
          (or (is-eq status "banned")
              (is-eq status "pending"))))
)

(define-private (is-active-user (user-profile (tuple (principal principal) (username (string-utf8 32)) (display-name (string-utf8 64)) (bio (string-utf8 256)) (avatar-url (optional (string-utf8 256))) (created-at uint) (follower-count uint) (following-count uint) (post-count uint) (verification-level uint) (moderation-status (string-ascii 16)) (tip-enabled bool) (total-tips-received uint))))
  (is-eq (get moderation-status user-profile) "active")
)

(define-private (is-valid-post-content (content (string-utf8 1024)))
  (and 
    (> (len content) u0)
    (<= (len content) (var-get max-post-length))
  )
)

(define-private (is-valid-tip-amount (amount uint))
  (and 
    (> amount u0)
    (>= amount (var-get min-tip-amount))
  )
)

(define-private (is-valid-notification-type (notification-type (string-ascii 16)))
  (or (is-eq notification-type "follow")
      (or (is-eq notification-type "like")
          (or (is-eq notification-type "reply")
              (or (is-eq notification-type "tip")
                  (is-eq notification-type "mention")))))
)

;; Helper function to safely create notification content
(define-private (create-notification-message (username (string-utf8 32)) (action (string-utf8 32)))
  (let ((base-msg (concat username action)))
    (if (<= (len base-msg) MAX-NOTIFICATION-CONTENT-LENGTH)
        base-msg
        (unwrap-panic (slice? base-msg u0 MAX-NOTIFICATION-CONTENT-LENGTH))
    )
  )
)

;; ===== CORE FUNCTIONS =====

;; Register a new user
(define-public (register-user
                (user-id (string-ascii 64))
                (username (string-utf8 32))
                (display-name (string-utf8 64))
                (bio (string-utf8 256))
                (avatar-url (optional (string-utf8 256))))
  (begin
    ;; Comprehensive input validation
    (asserts! (is-valid-user-id user-id) ERR-INVALID-INPUT)
    (asserts! (is-valid-username username) ERR-INVALID-INPUT)
    (asserts! (is-valid-display-name display-name) ERR-INVALID-INPUT)
    (asserts! (is-valid-bio bio) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? user-profiles { user-id: user-id })) ERR-ALREADY-EXISTS)
    
    ;; Validate avatar URL if provided
    (match avatar-url
      url (asserts! (<= (len url) u256) ERR-INVALID-INPUT)
      true
    )
    
    ;; Create user profile
    (map-set user-profiles
      { user-id: user-id }
      {
        principal: tx-sender,
        username: username,
        display-name: display-name,
        bio: bio,
        avatar-url: avatar-url,
        created-at: block-height,
        follower-count: u0,
        following-count: u0,
        post-count: u0,
        verification-level: u0,
        moderation-status: "active",
        tip-enabled: true,
        total-tips-received: u0
      }
    )
    
    (ok user-id)
  )
)

;; Update user profile
(define-public (update-profile
                (user-id (string-ascii 64))
                (display-name (string-utf8 64))
                (bio (string-utf8 256))
                (avatar-url (optional (string-utf8 256))))
  (let ((profile (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-NOT-FOUND)))
    ;; Authorization and validation checks
    (asserts! (is-eq tx-sender (get principal profile)) ERR-UNAUTHORIZED)
    (asserts! (is-active-user profile) ERR-FORBIDDEN)
    (asserts! (is-valid-display-name display-name) ERR-INVALID-INPUT)
    (asserts! (is-valid-bio bio) ERR-INVALID-INPUT)
    
    ;; Validate avatar URL if provided
    (match avatar-url
      url (asserts! (<= (len url) u256) ERR-INVALID-INPUT)
      true
    )
    
    (map-set user-profiles
      { user-id: user-id }
      (merge profile { 
        display-name: display-name,
        bio: bio,
        avatar-url: avatar-url
      })
    )
    
    (ok true)
  )
)

;; Follow another user
(define-public (follow-user
                (follower-id (string-ascii 64))
                (following-id (string-ascii 64)))
  (let ((follower-profile (unwrap! (map-get? user-profiles { user-id: follower-id }) ERR-NOT-FOUND))
        (following-profile (unwrap! (map-get? user-profiles { user-id: following-id }) ERR-NOT-FOUND)))
    
    ;; Enhanced validation and authorization
    (asserts! (is-eq tx-sender (get principal follower-profile)) ERR-UNAUTHORIZED)
    (asserts! (not (is-eq follower-id following-id)) ERR-INVALID-INPUT)
    (asserts! (is-active-user follower-profile) ERR-FORBIDDEN)
    (asserts! (is-active-user following-profile) ERR-FORBIDDEN)
    (asserts! (is-none (map-get? follows { follower: follower-id, following: following-id })) ERR-ALREADY-EXISTS)
    
    ;; Create follow relationship
    (map-set follows
      { follower: follower-id, following: following-id }
      { created-at: block-height }
    )
    
    ;; Update counts
    (map-set user-profiles
      { user-id: following-id }
      (merge following-profile { follower-count: (+ (get follower-count following-profile) u1) })
    )
    
    (map-set user-profiles
      { user-id: follower-id }
      (merge follower-profile { following-count: (+ (get following-count follower-profile) u1) })
    )
    
    ;; Create notification with proper string handling
    (try! (create-notification 
          following-id 
          (some follower-id)
          "follow" 
          none 
          (create-notification-message (get username follower-profile) u" followed you")))
    
    (ok true)
  )
)

;; Unfollow a user
(define-public (unfollow-user
                (follower-id (string-ascii 64))
                (following-id (string-ascii 64)))
  (let ((follower-profile (unwrap! (map-get? user-profiles { user-id: follower-id }) ERR-NOT-FOUND))
        (following-profile (unwrap! (map-get? user-profiles { user-id: following-id }) ERR-NOT-FOUND)))
    
    (asserts! (is-eq tx-sender (get principal follower-profile)) ERR-UNAUTHORIZED)
    (asserts! (not (is-eq follower-id following-id)) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? follows { follower: follower-id, following: following-id })) ERR-NOT-FOUND)
    
    ;; Remove follow relationship
    (map-delete follows { follower: follower-id, following: following-id })
    
    ;; Update counts with underflow protection
    (map-set user-profiles
      { user-id: following-id }
      (merge following-profile { 
        follower-count: (if (> (get follower-count following-profile) u0)
                           (- (get follower-count following-profile) u1)
                           u0)
      })
    )
    
    (map-set user-profiles
      { user-id: follower-id }
      (merge follower-profile { 
        following-count: (if (> (get following-count follower-profile) u0)
                            (- (get following-count follower-profile) u1)
                            u0)
      })
    )
    
    (ok true)
  )
)

;; Create a new post
(define-public (create-post
                (author-id (string-ascii 64))
                (content (string-utf8 1024))
                (parent-post-id (optional uint))
                (visibility (string-ascii 16))
                (is-premium bool)
                (monetization-enabled bool))
  (let ((user-profile (unwrap! (map-get? user-profiles { user-id: author-id }) ERR-NOT-FOUND))
        (content-hash (sha256 (unwrap-panic (to-consensus-buff? content))))
        (post-id (var-get next-post-id)))
    
    ;; Comprehensive validation
    (asserts! (is-eq tx-sender (get principal user-profile)) ERR-UNAUTHORIZED)
    (asserts! (is-active-user user-profile) ERR-FORBIDDEN)
    (asserts! (is-valid-post-content content) ERR-INVALID-INPUT)
    (asserts! (is-valid-visibility visibility) ERR-INVALID-INPUT)
    
    ;; Validate parent post if provided
    (match parent-post-id
      parent-id (let ((parent-post (unwrap! (map-get? posts { post-id: parent-id }) ERR-NOT-FOUND)))
                  (asserts! (is-eq (get moderation-status parent-post) "active") ERR-FORBIDDEN)
                  
                  ;; Update parent post reply count
                  (map-set posts
                    { post-id: parent-id }
                    (merge parent-post { reply-count: (+ (get reply-count parent-post) u1) })
                  )
                  
                  ;; Notify parent post author if different from current user
                  (if (not (is-eq (get author parent-post) author-id))
                      (begin
                        (try! (create-notification 
                              (get author parent-post) 
                              (some author-id)
                              "reply" 
                              (some parent-id) 
                              (create-notification-message (get username user-profile) u" replied to your post")))
                        true)
                      true)
                )
      true
    )
    
    ;; Create the post
    (map-set posts
      { post-id: post-id }
      {
        author: author-id,
        content-hash: content-hash,
        content: content,
        created-at: block-height,
        parent-post-id: parent-post-id,
        like-count: u0,
        reply-count: u0,
        visibility: visibility,
        is-premium: is-premium,
        monetization-enabled: monetization-enabled,
        tips-received: u0,
        moderation-status: "active"
      }
    )
    
    ;; Update user's post count
    (map-set user-profiles
      { user-id: author-id }
      (merge user-profile { post-count: (+ (get post-count user-profile) u1) })
    )
    
    ;; Increment post ID counter
    (var-set next-post-id (+ post-id u1))
    
    (ok post-id)
  )
)

;; Like a post
(define-public (like-post
                (user-id (string-ascii 64))
                (post-id uint))
  (let ((user-profile (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-NOT-FOUND))
        (post (unwrap! (map-get? posts { post-id: post-id }) ERR-NOT-FOUND))
        (interaction (map-get? post-interactions { post-id: post-id, user-id: user-id })))
    
    (asserts! (is-eq tx-sender (get principal user-profile)) ERR-UNAUTHORIZED)
    (asserts! (is-active-user user-profile) ERR-FORBIDDEN)
    (asserts! (is-eq (get moderation-status post) "active") ERR-FORBIDDEN)
    (asserts! (not (is-eq (get author post) user-id)) ERR-INVALID-INPUT) ;; Can't like own post
    
    ;; Handle interaction
    (match interaction
      existing-interaction 
        (begin
          (asserts! (not (get liked existing-interaction)) ERR-ALREADY-EXISTS)
          (map-set post-interactions
            { post-id: post-id, user-id: user-id }
            (merge existing-interaction { liked: true, interacted-at: block-height })
          )
        )
      (map-set post-interactions
        { post-id: post-id, user-id: user-id }
        { liked: true, bookmarked: false, interacted-at: block-height }
      )
    )
    
    ;; Update post like count
    (map-set posts
      { post-id: post-id }
      (merge post { like-count: (+ (get like-count post) u1) })
    )
    
    ;; Create notification for post author
    (try! (create-notification 
          (get author post) 
          (some user-id)
          "like" 
          (some post-id) 
          (create-notification-message (get username user-profile) u" liked your post")))
    
    (ok true)
  )
)

;; Unlike a post
(define-public (unlike-post
                (user-id (string-ascii 64))
                (post-id uint))
  (let ((user-profile (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-NOT-FOUND))
        (post (unwrap! (map-get? posts { post-id: post-id }) ERR-NOT-FOUND))
        (interaction (unwrap! (map-get? post-interactions { post-id: post-id, user-id: user-id }) ERR-NOT-FOUND)))
    
    (asserts! (is-eq tx-sender (get principal user-profile)) ERR-UNAUTHORIZED)
    (asserts! (get liked interaction) ERR-INVALID-INPUT)
    
    ;; Update interaction
    (map-set post-interactions
      { post-id: post-id, user-id: user-id }
      (merge interaction { liked: false, interacted-at: block-height })
    )
    
    ;; Update post like count with underflow protection
    (map-set posts
      { post-id: post-id }
      (merge post { 
        like-count: (if (> (get like-count post) u0)
                       (- (get like-count post) u1)
                       u0)
      })
    )
    
    (ok true)
  )
)

;; Send a tip for content
(define-public (send-tip
                (tipper-id (string-ascii 64))
                (recipient-id (string-ascii 64))
                (post-id (optional uint))
                (amount uint))
  (let ((tipper-profile (unwrap! (map-get? user-profiles { user-id: tipper-id }) ERR-NOT-FOUND))
        (recipient-profile (unwrap! (map-get? user-profiles { user-id: recipient-id }) ERR-NOT-FOUND)))
    
    ;; Enhanced tip validation
    (asserts! (is-eq tx-sender (get principal tipper-profile)) ERR-UNAUTHORIZED)
    (asserts! (is-active-user tipper-profile) ERR-FORBIDDEN)
    (asserts! (is-active-user recipient-profile) ERR-FORBIDDEN)
    (asserts! (get tip-enabled recipient-profile) ERR-FORBIDDEN)
    (asserts! (not (is-eq tipper-id recipient-id)) ERR-INVALID-INPUT)
    (asserts! (is-valid-tip-amount amount) ERR-INVALID-AMOUNT)
    
    ;; Check if sender has sufficient balance
    (asserts! (>= (stx-get-balance tx-sender) amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Validate post if provided
    (match post-id
      pid (let ((post (unwrap! (map-get? posts { post-id: pid }) ERR-NOT-FOUND)))
            (asserts! (is-eq (get author post) recipient-id) ERR-INVALID-INPUT)
            (asserts! (get monetization-enabled post) ERR-FORBIDDEN)
            (asserts! (is-eq (get moderation-status post) "active") ERR-FORBIDDEN)
            
            ;; Update post tips
            (map-set posts
              { post-id: pid }
              (merge post { tips-received: (+ (get tips-received post) amount) })
            )
          )
      true
    )
    
    ;; Process payment with proper fee calculation
    (let ((platform-fee (/ (* amount (var-get platform-fee-percentage)) u10000))
          (recipient-amount (- amount platform-fee)))
      
      (asserts! (> recipient-amount u0) ERR-INVALID-AMOUNT)
      
      ;; Transfer tip to contract first
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
      
      ;; Transfer platform fee
      (if (> platform-fee u0)
          (as-contract (try! (stx-transfer? platform-fee tx-sender (var-get fee-recipient))))
          true)
      
      ;; Transfer recipient amount
      (as-contract (try! (stx-transfer? recipient-amount tx-sender (get principal recipient-profile))))
      
      ;; Update recipient's total tips
      (map-set user-profiles
        { user-id: recipient-id }
        (merge recipient-profile { total-tips-received: (+ (get total-tips-received recipient-profile) amount) })
      )
      
      ;; Create notification
      (try! (create-notification 
            recipient-id 
            (some tipper-id)
            "tip" 
            post-id 
            (create-notification-message (get username tipper-profile) u" sent you a tip")))
      
      (ok recipient-amount)
    )
  )
)

;; Mark notification as read
(define-public (mark-notification-read
                (user-id (string-ascii 64))
                (notification-id uint))
  (let ((user-profile (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-NOT-FOUND))
        (notification (unwrap! (map-get? notifications { notification-id: notification-id }) ERR-NOT-FOUND)))
    
    (asserts! (is-eq tx-sender (get principal user-profile)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get recipient notification) user-id) ERR-UNAUTHORIZED)
    
    (map-set notifications
      { notification-id: notification-id }
      (merge notification { read: true })
    )
    
    (ok true)
  )
)

;; Create a notification
(define-private (create-notification
                (recipient (string-ascii 64))
                (sender (optional (string-ascii 64)))
                (notification-type (string-ascii 16))
                (related-post-id (optional uint))
                (content (string-utf8 256)))
  (let ((notification-id (var-get next-notification-id)))
    
    ;; Validate inputs
    (asserts! (is-valid-notification-type notification-type) ERR-INVALID-INPUT)
    (asserts! (<= (len content) MAX-NOTIFICATION-CONTENT-LENGTH) ERR-INVALID-INPUT)
    
    (map-set notifications
      { notification-id: notification-id }
      {
        recipient: recipient,
        sender: sender,
        notification-type: notification-type,
        related-post-id: related-post-id,
        created-at: block-height,
        read: false,
        content: content
      }
    )
    
    (var-set next-notification-id (+ notification-id u1))
    (ok notification-id)
  )
)

;; ===== ADMIN FUNCTIONS =====

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender (var-get fee-recipient)) ERR-UNAUTHORIZED)
    (asserts! (<= new-fee u1000) ERR-INVALID-INPUT) ;; Max 10%
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (update-min-tip-amount (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get fee-recipient)) ERR-UNAUTHORIZED)
    (asserts! (> new-amount u0) ERR-INVALID-INPUT)
    (var-set min-tip-amount new-amount)
    (ok true)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

(define-read-only (get-user-profile (user-id (string-ascii 64)))
  (ok (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-NOT-FOUND))
)

(define-read-only (get-post (post-id uint))
  (ok (unwrap! (map-get? posts { post-id: post-id }) ERR-NOT-FOUND))
)

(define-read-only (is-following (follower-id (string-ascii 64)) (following-id (string-ascii 64)))
  (is-some (map-get? follows { follower: follower-id, following: following-id }))
)

(define-read-only (get-post-interaction (user-id (string-ascii 64)) (post-id uint))
  (ok (default-to 
        { liked: false, bookmarked: false, interacted-at: u0 }
        (map-get? post-interactions { post-id: post-id, user-id: user-id })
      ))
)

(define-read-only (get-notification (notification-id uint))
  (ok (unwrap! (map-get? notifications { notification-id: notification-id }) ERR-NOT-FOUND))
)

(define-read-only (get-next-post-id)
  (var-get next-post-id)
)

(define-read-only (get-next-notification-id)
  (var-get next-notification-id)
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percentage)
)

(define-read-only (get-min-tip-amount)
  (var-get min-tip-amount)
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)