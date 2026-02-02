;; CineFi Royalties Exchange
;; Tokenized Film Streaming Revenue Rights Trading Platform

;; Error Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FILM-NOT-FOUND (err u101))
(define-constant ERR-FILM-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-LISTING-NOT-FOUND (err u105))
(define-constant ERR-INVALID-PRICE (err u106))
(define-constant ERR-CANNOT-BUY-OWN-LISTING (err u107))
(define-constant ERR-FILM-PAUSED (err u108))
(define-constant ERR-INVALID-FILM-ID (err u109))
(define-constant ERR-NO-TOKENS-TO-MINT (err u110))
(define-constant ERR-ZERO-REVENUE (err u111))
(define-constant ERR-NO-REVENUE-TO-CLAIM (err u112))
(define-constant ERR-TRANSFER-FAILED (err u113))
(define-constant ERR-INVALID-TITLE (err u114))
(define-constant ERR-LISTING-ALREADY-EXISTS (err u115))

;; Contract Owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data Variables
(define-data-var next-film-id uint u1)
(define-data-var next-listing-id uint u1)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)
(define-data-var total-films-registered uint u0)
(define-data-var total-volume-traded uint u0)

;; Film Data Structure
(define-map films
  { film-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    genre: (string-ascii 50),
    release-date: uint,
    total-supply: uint,
    circulating-supply: uint,
    total-revenue-deposited: uint,
    revenue-per-token: uint,
    is-active: bool,
    registration-block: uint
  }
)

;; Token Balances: (film-id, holder) -> balance
(define-map token-balances
  { film-id: uint, holder: principal }
  { balance: uint }
)

;; Revenue Claims: (film-id, holder) -> claimed-amount
(define-map revenue-claims
  { film-id: uint, holder: principal }
  { 
    total-claimed: uint,
    last-claim-revenue-per-token: uint
  }
)

;; Marketplace Listings
(define-map listings
  { listing-id: uint }
  {
    seller: principal,
    film-id: uint,
    amount: uint,
    price-per-token: uint,
    total-price: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Active Listings by Seller: (seller, film-id) -> listing-id
(define-map seller-active-listings
  { seller: principal, film-id: uint }
  { listing-id: uint }
)

;; Film Statistics
(define-map film-statistics
  { film-id: uint }
  {
    total-trades: uint,
    total-volume: uint,
    highest-price: uint,
    lowest-price: uint
  }
)

;; User Portfolio Stats
(define-map user-portfolio
  { user: principal }
  {
    films-owned: uint,
    total-tokens-held: uint,
    total-revenue-claimed: uint
  }
)

;; Read-Only Functions

(define-read-only (get-film-details (film-id uint))
  (ok (map-get? films { film-id: film-id }))
)

(define-read-only (get-token-balance (film-id uint) (holder principal))
  (default-to 
    u0 
    (get balance (map-get? token-balances { film-id: film-id, holder: holder }))
  )
)

(define-read-only (get-listing-details (listing-id uint))
  (ok (map-get? listings { listing-id: listing-id }))
)

(define-read-only (get-film-statistics (film-id uint))
  (ok (map-get? film-statistics { film-id: film-id }))
)

(define-read-only (get-user-portfolio (user principal))
  (ok (map-get? user-portfolio { user: user }))
)

(define-read-only (calculate-claimable-revenue (film-id uint) (holder principal))
  (let
    (
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
      (token-balance (get-token-balance film-id holder))
      (claim-data (default-to 
        { total-claimed: u0, last-claim-revenue-per-token: u0 }
        (map-get? revenue-claims { film-id: film-id, holder: holder })
      ))
      (current-revenue-per-token (get revenue-per-token film-data))
      (last-claimed-rate (get last-claim-revenue-per-token claim-data))
      (revenue-per-token-increase (- current-revenue-per-token last-claimed-rate))
      (claimable (* token-balance revenue-per-token-increase))
    )
    (ok claimable)
  )
)

(define-read-only (get-next-film-id)
  (ok (var-get next-film-id))
)

(define-read-only (get-next-listing-id)
  (ok (var-get next-listing-id))
)

(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (get-total-films-registered)
  (ok (var-get total-films-registered))
)

(define-read-only (get-total-volume-traded)
  (ok (var-get total-volume-traded))
)

(define-read-only (get-seller-active-listing (seller principal) (film-id uint))
  (ok (map-get? seller-active-listings { seller: seller, film-id: film-id }))
)

;; Private Helper Functions

(define-private (update-film-statistics (film-id uint) (volume uint) (price uint))
  (let
    (
      (current-stats (default-to
        { total-trades: u0, total-volume: u0, highest-price: u0, lowest-price: u0 }
        (map-get? film-statistics { film-id: film-id })
      ))
      (new-highest (if (> price (get highest-price current-stats)) price (get highest-price current-stats)))
      (new-lowest (if (or (is-eq (get lowest-price current-stats) u0) (< price (get lowest-price current-stats))) 
                      price 
                      (get lowest-price current-stats)))
    )
    (map-set film-statistics
      { film-id: film-id }
      {
        total-trades: (+ (get total-trades current-stats) u1),
        total-volume: (+ (get total-volume current-stats) volume),
        highest-price: new-highest,
        lowest-price: new-lowest
      }
    )
  )
)

(define-private (update-user-portfolio-add (user principal) (tokens uint))
  (let
    (
      (current-portfolio (default-to
        { films-owned: u0, total-tokens-held: u0, total-revenue-claimed: u0 }
        (map-get? user-portfolio { user: user })
      ))
    )
    (map-set user-portfolio
      { user: user }
      {
        films-owned: (+ (get films-owned current-portfolio) u1),
        total-tokens-held: (+ (get total-tokens-held current-portfolio) tokens),
        total-revenue-claimed: (get total-revenue-claimed current-portfolio)
      }
    )
  )
)

(define-private (update-user-portfolio-tokens (user principal) (tokens-change int))
  (let
    (
      (current-portfolio (default-to
        { films-owned: u0, total-tokens-held: u0, total-revenue-claimed: u0 }
        (map-get? user-portfolio { user: user })
      ))
      (current-tokens (get total-tokens-held current-portfolio))
      (new-tokens (if (< tokens-change 0)
                     (if (>= current-tokens (to-uint (* tokens-change -1)))
                         (- current-tokens (to-uint (* tokens-change -1)))
                         u0)
                     (+ current-tokens (to-uint tokens-change))))
    )
    (map-set user-portfolio
      { user: user }
      {
        films-owned: (get films-owned current-portfolio),
        total-tokens-held: new-tokens,
        total-revenue-claimed: (get total-revenue-claimed current-portfolio)
      }
    )
  )
)

;; Public Functions

;; Register a new film
(define-public (register-film (title (string-ascii 100)) (genre (string-ascii 50)) (release-date uint) (total-supply uint))
  (let
    (
      (film-id (var-get next-film-id))
      (registration-block stacks-block-height)
    )
    (asserts! (> (len title) u0) ERR-INVALID-TITLE)
    (asserts! (> total-supply u0) ERR-NO-TOKENS-TO-MINT)
    (asserts! (is-none (map-get? films { film-id: film-id })) ERR-FILM-ALREADY-EXISTS)
    
    (map-set films
      { film-id: film-id }
      {
        owner: tx-sender,
        title: title,
        genre: genre,
        release-date: release-date,
        total-supply: total-supply,
        circulating-supply: u0,
        total-revenue-deposited: u0,
        revenue-per-token: u0,
        is-active: true,
        registration-block: registration-block
      }
    )
    
    (var-set next-film-id (+ film-id u1))
    (var-set total-films-registered (+ (var-get total-films-registered) u1))
    
    (ok film-id)
  )
)

;; Mint revenue tokens for a film
(define-public (mint-tokens (film-id uint) (amount uint) (recipient principal))
  (let
    (
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
      (current-balance (get-token-balance film-id recipient))
      (new-circulating (+ (get circulating-supply film-data) amount))
    )
    (asserts! (is-eq tx-sender (get owner film-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= new-circulating (get total-supply film-data)) ERR-INVALID-AMOUNT)
    (asserts! (get is-active film-data) ERR-FILM-PAUSED)
    
    (map-set token-balances
      { film-id: film-id, holder: recipient }
      { balance: (+ current-balance amount) }
    )
    
    (map-set films
      { film-id: film-id }
      (merge film-data { circulating-supply: new-circulating })
    )
    
    (if (is-eq current-balance u0)
      (update-user-portfolio-add recipient amount)
      (update-user-portfolio-tokens recipient (to-int amount))
    )
    
    (ok true)
  )
)

;; Create a marketplace listing
(define-public (create-listing (film-id uint) (amount uint) (price-per-token uint))
  (let
    (
      (listing-id (var-get next-listing-id))
      (seller-balance (get-token-balance film-id tx-sender))
      (total-price (* amount price-per-token))
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
      (existing-listing (map-get? seller-active-listings { seller: tx-sender, film-id: film-id }))
    )
    (asserts! (is-none existing-listing) ERR-LISTING-ALREADY-EXISTS)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> price-per-token u0) ERR-INVALID-PRICE)
    (asserts! (>= seller-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (get is-active film-data) ERR-FILM-PAUSED)
    
    (map-set listings
      { listing-id: listing-id }
      {
        seller: tx-sender,
        film-id: film-id,
        amount: amount,
        price-per-token: price-per-token,
        total-price: total-price,
        is-active: true,
        created-at: stacks-block-height
      }
    )
    
    (map-set seller-active-listings
      { seller: tx-sender, film-id: film-id }
      { listing-id: listing-id }
    )
    
    (var-set next-listing-id (+ listing-id u1))
    
    (ok listing-id)
  )
)

;; Buy tokens from a listing
(define-public (buy-listing (listing-id uint))
  (let
    (
      (listing-data (unwrap! (map-get? listings { listing-id: listing-id }) ERR-LISTING-NOT-FOUND))
      (seller (get seller listing-data))
      (buyer tx-sender)
      (film-id (get film-id listing-data))
      (amount (get amount listing-data))
      (total-price (get total-price listing-data))
      (price-per-token (get price-per-token listing-data))
      (seller-balance (get-token-balance film-id seller))
      (buyer-balance (get-token-balance film-id buyer))
      (platform-fee (/ (* total-price (var-get platform-fee-percentage)) u10000))
      (seller-proceeds (- total-price platform-fee))
    )
    (asserts! (get is-active listing-data) ERR-LISTING-NOT-FOUND)
    (asserts! (not (is-eq seller buyer)) ERR-CANNOT-BUY-OWN-LISTING)
    (asserts! (>= seller-balance amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer STX from buyer to seller
    (unwrap! (stx-transfer? seller-proceeds buyer seller) ERR-TRANSFER-FAILED)
    
    ;; Transfer platform fee to contract owner
    (if (> platform-fee u0)
      (unwrap! (stx-transfer? platform-fee buyer CONTRACT-OWNER) ERR-TRANSFER-FAILED)
      true
    )
    
    ;; Transfer tokens
    (map-set token-balances
      { film-id: film-id, holder: seller }
      { balance: (- seller-balance amount) }
    )
    
    (map-set token-balances
      { film-id: film-id, holder: buyer }
      { balance: (+ buyer-balance amount) }
    )
    
    ;; Deactivate listing
    (map-set listings
      { listing-id: listing-id }
      (merge listing-data { is-active: false })
    )
    
    ;; Remove from active listings
    (map-delete seller-active-listings { seller: seller, film-id: film-id })
    
    ;; Update statistics
    (update-film-statistics film-id total-price price-per-token)
    (var-set total-volume-traded (+ (var-get total-volume-traded) total-price))
    
    ;; Update portfolios
    (update-user-portfolio-tokens seller (* -1 (to-int amount)))
    (if (is-eq buyer-balance u0)
      (update-user-portfolio-add buyer amount)
      (update-user-portfolio-tokens buyer (to-int amount))
    )
    
    (ok true)
  )
)

;; Cancel a listing
(define-public (cancel-listing (listing-id uint))
  (let
    (
      (listing-data (unwrap! (map-get? listings { listing-id: listing-id }) ERR-LISTING-NOT-FOUND))
      (seller (get seller listing-data))
      (film-id (get film-id listing-data))
    )
    (asserts! (is-eq tx-sender seller) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active listing-data) ERR-LISTING-NOT-FOUND)
    
    (map-set listings
      { listing-id: listing-id }
      (merge listing-data { is-active: false })
    )
    
    (map-delete seller-active-listings { seller: seller, film-id: film-id })
    
    (ok true)
  )
)

;; Deposit streaming revenue for distribution
(define-public (deposit-revenue (film-id uint) (amount uint))
  (let
    (
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
      (circulating (get circulating-supply film-data))
      (new-total-revenue (+ (get total-revenue-deposited film-data) amount))
      (revenue-per-token-increase (/ amount circulating))
      (new-revenue-per-token (+ (get revenue-per-token film-data) revenue-per-token-increase))
    )
    (asserts! (is-eq tx-sender (get owner film-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-ZERO-REVENUE)
    (asserts! (> circulating u0) ERR-INVALID-AMOUNT)
    
    (unwrap! (stx-transfer? amount tx-sender (as-contract tx-sender)) ERR-TRANSFER-FAILED)
    
    (map-set films
      { film-id: film-id }
      (merge film-data {
        total-revenue-deposited: new-total-revenue,
        revenue-per-token: new-revenue-per-token
      })
    )
    
    (ok true)
  )
)

;; Claim accumulated revenue
(define-public (claim-revenue (film-id uint))
  (let
    (
      (claimable-amount (unwrap! (calculate-claimable-revenue film-id tx-sender) ERR-FILM-NOT-FOUND))
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
      (claim-data (default-to 
        { total-claimed: u0, last-claim-revenue-per-token: u0 }
        (map-get? revenue-claims { film-id: film-id, holder: tx-sender })
      ))
      (current-revenue-per-token (get revenue-per-token film-data))
      (new-total-claimed (+ (get total-claimed claim-data) claimable-amount))
      (current-portfolio (default-to
        { films-owned: u0, total-tokens-held: u0, total-revenue-claimed: u0 }
        (map-get? user-portfolio { user: tx-sender })
      ))
    )
    (asserts! (> claimable-amount u0) ERR-NO-REVENUE-TO-CLAIM)
    
    (unwrap! (as-contract (stx-transfer? claimable-amount tx-sender tx-sender)) ERR-TRANSFER-FAILED)
    
    (map-set revenue-claims
      { film-id: film-id, holder: tx-sender }
      {
        total-claimed: new-total-claimed,
        last-claim-revenue-per-token: current-revenue-per-token
      }
    )
    
    (map-set user-portfolio
      { user: tx-sender }
      (merge current-portfolio {
        total-revenue-claimed: (+ (get total-revenue-claimed current-portfolio) claimable-amount)
      })
    )
    
    (ok claimable-amount)
  )
)

;; Toggle film active status
(define-public (toggle-film-status (film-id uint))
  (let
    (
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner film-data)) ERR-NOT-AUTHORIZED)
    
    (map-set films
      { film-id: film-id }
      (merge film-data { is-active: (not (get is-active film-data)) })
    )
    
    (ok true)
  )
)

;; Transfer tokens between users (direct P2P)
(define-public (transfer-tokens (film-id uint) (amount uint) (recipient principal))
  (let
    (
      (sender-balance (get-token-balance film-id tx-sender))
      (recipient-balance (get-token-balance film-id recipient))
      (film-data (unwrap! (map-get? films { film-id: film-id }) ERR-FILM-NOT-FOUND))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= sender-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (get is-active film-data) ERR-FILM-PAUSED)
    
    (map-set token-balances
      { film-id: film-id, holder: tx-sender }
      { balance: (- sender-balance amount) }
    )
    
    (map-set token-balances
      { film-id: film-id, holder: recipient }
      { balance: (+ recipient-balance amount) }
    )
    
    (update-user-portfolio-tokens tx-sender (* -1 (to-int amount)))
    
    (if (is-eq recipient-balance u0)
      (update-user-portfolio-add recipient amount)
      (update-user-portfolio-tokens recipient (to-int amount))
    )
    
    (ok true)
  )
)

;; title: cinefi-exchange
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

