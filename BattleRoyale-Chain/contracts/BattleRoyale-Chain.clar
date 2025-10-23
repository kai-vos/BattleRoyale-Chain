;; Battle Royale Chain - Tournament Smart Contract
;; A competitive battle royale game with automated prize distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-tournament-full (err u103))
(define-constant err-tournament-started (err u104))
(define-constant err-tournament-not-started (err u105))
(define-constant err-insufficient-payment (err u106))
(define-constant err-already-finished (err u107))
(define-constant err-invalid-placement (err u108))

;; Data Variables
(define-data-var tournament-counter uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Data Maps
(define-map tournaments
  uint
  {
    creator: principal,
    entry-fee: uint,
    prize-pool: uint,
    max-players: uint,
    current-players: uint,
    status: (string-ascii 20),
    winner: (optional principal),
    second-place: (optional principal),
    third-place: (optional principal),
    created-at: uint
  }
)

(define-map tournament-players
  { tournament-id: uint, player: principal }
  { 
    registered: bool,
    placement: uint,
    prize-claimed: bool
  }
)

(define-map player-stats
  principal
  {
    tournaments-played: uint,
    tournaments-won: uint,
    total-earnings: uint
  }
)

;; Read-only functions
(define-read-only (get-tournament (tournament-id uint))
  (map-get? tournaments tournament-id)
)

(define-read-only (get-player-registration (tournament-id uint) (player principal))
  (map-get? tournament-players { tournament-id: tournament-id, player: player })
)

(define-read-only (get-player-stats (player principal))
  (default-to
    { tournaments-played: u0, tournaments-won: u0, total-earnings: u0 }
    (map-get? player-stats player)
  )
)

(define-read-only (get-tournament-count)
  (var-get tournament-counter)
)

(define-read-only (calculate-prizes (prize-pool uint))
  (let
    (
      (platform-fee (/ (* prize-pool (var-get platform-fee-percentage)) u100))
      (distributable (- prize-pool platform-fee))
      (first-prize (/ (* distributable u50) u100))
      (second-prize (/ (* distributable u30) u100))
      (third-prize (/ (* distributable u20) u100))
    )
    {
      platform-fee: platform-fee,
      first-prize: first-prize,
      second-prize: second-prize,
      third-prize: third-prize
    }
  )
)

;; Public functions
(define-public (create-tournament (entry-fee uint) (max-players uint))
  (let
    (
      (tournament-id (+ (var-get tournament-counter) u1))
    )
    (asserts! (> max-players u2) (err u109))
    (map-set tournaments tournament-id
      {
        creator: tx-sender,
        entry-fee: entry-fee,
        prize-pool: u0,
        max-players: max-players,
        current-players: u0,
        status: "open",
        winner: none,
        second-place: none,
        third-place: none,
        created-at: stacks-block-height
      }
    )
    (var-set tournament-counter tournament-id)
    (ok tournament-id)
  )
)

(define-public (register-for-tournament (tournament-id uint))
  (let
    (
      (tournament (unwrap! (get-tournament tournament-id) err-not-found))
      (entry-fee (get entry-fee tournament))
      (current-players (get current-players tournament))
    )
    ;; Validations
    (asserts! (is-eq (get status tournament) "open") err-tournament-started)
    (asserts! (< current-players (get max-players tournament)) err-tournament-full)
    (asserts! (is-none (get-player-registration tournament-id tx-sender)) err-already-registered)
    
    ;; Transfer entry fee
    (try! (stx-transfer? entry-fee tx-sender (as-contract tx-sender)))
    
    ;; Register player
    (map-set tournament-players
      { tournament-id: tournament-id, player: tx-sender }
      { registered: true, placement: u0, prize-claimed: false }
    )
    
    ;; Update tournament
    (map-set tournaments tournament-id
      (merge tournament {
        current-players: (+ current-players u1),
        prize-pool: (+ (get prize-pool tournament) entry-fee)
      })
    )
    
    (ok true)
  )
)

(define-public (start-tournament (tournament-id uint))
  (let
    (
      (tournament (unwrap! (get-tournament tournament-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator tournament)) err-owner-only)
    (asserts! (is-eq (get status tournament) "open") err-tournament-started)
    (asserts! (>= (get current-players tournament) u3) (err u110))
    
    (map-set tournaments tournament-id
      (merge tournament { status: "in-progress" })
    )
    (ok true)
  )
)

(define-public (finish-tournament 
  (tournament-id uint) 
  (winner principal)
  (second principal)
  (third principal))
  (let
    (
      (tournament (unwrap! (get-tournament tournament-id) err-not-found))
      (prizes (calculate-prizes (get prize-pool tournament)))
    )
    (asserts! (is-eq tx-sender (get creator tournament)) err-owner-only)
    (asserts! (is-eq (get status tournament) "in-progress") err-tournament-not-started)
    
    ;; Validate all players are registered
    (asserts! (is-some (get-player-registration tournament-id winner)) err-not-found)
    (asserts! (is-some (get-player-registration tournament-id second)) err-not-found)
    (asserts! (is-some (get-player-registration tournament-id third)) err-not-found)
    
    ;; Update placements
    (map-set tournament-players { tournament-id: tournament-id, player: winner }
      (merge (unwrap-panic (get-player-registration tournament-id winner)) { placement: u1 }))
    (map-set tournament-players { tournament-id: tournament-id, player: second }
      (merge (unwrap-panic (get-player-registration tournament-id second)) { placement: u2 }))
    (map-set tournament-players { tournament-id: tournament-id, player: third }
      (merge (unwrap-panic (get-player-registration tournament-id third)) { placement: u3 }))
    
    ;; Update tournament
    (map-set tournaments tournament-id
      (merge tournament {
        status: "finished",
        winner: (some winner),
        second-place: (some second),
        third-place: (some third)
      })
    )
    
    ;; Distribute prizes automatically
    (try! (as-contract (stx-transfer? (get first-prize prizes) tx-sender winner)))
    (try! (as-contract (stx-transfer? (get second-prize prizes) tx-sender second)))
    (try! (as-contract (stx-transfer? (get third-prize prizes) tx-sender third)))
    (try! (as-contract (stx-transfer? (get platform-fee prizes) tx-sender contract-owner)))
    
    ;; Update player stats
    (update-player-stats winner (get first-prize prizes) true)
    (update-player-stats second (get second-prize prizes) false)
    (update-player-stats third (get third-prize prizes) false)
    
    ;; Mark prizes as claimed
    (map-set tournament-players { tournament-id: tournament-id, player: winner }
      (merge (unwrap-panic (get-player-registration tournament-id winner)) { prize-claimed: true }))
    (map-set tournament-players { tournament-id: tournament-id, player: second }
      (merge (unwrap-panic (get-player-registration tournament-id second)) { prize-claimed: true }))
    (map-set tournament-players { tournament-id: tournament-id, player: third }
      (merge (unwrap-panic (get-player-registration tournament-id third)) { prize-claimed: true }))
    
    (ok true)
  )
)

;; Private functions
(define-private (update-player-stats (player principal) (earnings uint) (is-winner bool))
  (let
    (
      (stats (get-player-stats player))
    )
    (map-set player-stats player
      {
        tournaments-played: (+ (get tournaments-played stats) u1),
        tournaments-won: (if is-winner (+ (get tournaments-won stats) u1) (get tournaments-won stats)),
        total-earnings: (+ (get total-earnings stats) earnings)
      }
    )
  )
)

;; Admin functions
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) (err u111)) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)