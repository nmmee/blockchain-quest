;; QuestForge - Blockchain Adventure Task System

(define-trait quest-nft
  ((transfer (uint principal principal) (response bool uint))
   (get-owner (uint) (response (optional principal) uint))
   (get-last-token-id () (response uint uint))
   (get-token-uri (uint) (response (optional (string-utf8 256)) uint))))

(define-constant ERR-FORBIDDEN (err u400))
(define-constant ERR-QUEST-TOO-EASY (err u401))
(define-constant ERR-INVALID-ADVENTURER (err u402))
(define-constant ERR-LEGENDARY-OBTAINED (err u403))
(define-constant ERR-REALM-CLOSED (err u404))
(define-constant ERR-EXECUTION-ERROR (err u405))
(define-constant ERR-WEAK-ADVENTURER (err u406))
(define-constant ERR-NO-RECORD (err u407))
(define-constant ERR-NULL-QUEST (err u408))
(define-constant ERR-COOLDOWN-ACTIVE (err u409))
(define-constant ERR-INSUFFICIENT-GLORY (err u410))
(define-constant ERR-PARTY-FULL (err u411))
(define-constant ERR-NOT-PARTY-LEADER (err u412))

(define-constant guild-master tx-sender)
(define-constant achievement-uri "https://questforge.game/trophy")
(define-constant legendary-requirement u7)
(define-constant glory-multiplier u20)
(define-constant daily-reset u144)
(define-constant powerup-cooldown u72)
(define-constant max-party-size u5)

(define-data-var quest-difficulty uint u250000)
(define-data-var realm-glory uint u0)
(define-data-var adventurer-count uint u0)
(define-data-var realm-status bool true)
(define-data-var quest-sequence uint u0)
(define-data-var party-counter uint u0)

(define-map adventurer-stats principal 
  {glory-earned: uint, quests-done: uint, last-quest: uint, 
   legendary-claimed: bool, quest-chain: uint})

(define-map quest-history uint 
  {hero: principal, reward: uint, completed-at: uint, 
   trophy-id: uint, quest-type: (optional (string-ascii 64))})

(define-map powerup-tracker principal uint)

(define-map party-roster uint 
  {leader: principal, members: (list 5 principal), 
   created-at: uint, total-glory: uint})

(define-map adventurer-party principal uint)

(define-fungible-token glory-points)

(define-private (is-guild-master) (is-eq tx-sender guild-master))

(define-private (load-adventurer (hero principal))
  (default-to {glory-earned: u0, quests-done: u0, last-quest: u0, 
               legendary-claimed: false, quest-chain: u0}
              (map-get? adventurer-stats hero)))

(define-private (advance-progress (hero principal) (reward uint))
  (let ((stats (load-adventurer hero))
        (quest-increment (+ (get quests-done stats) u1))
        (glory-total (+ (get glory-earned stats) reward))
        (previous-quest (get last-quest stats))
        (chain-length (if (< (- block-height previous-quest) daily-reset)
                        (+ (get quest-chain stats) u1) u1)))
    (map-set adventurer-stats hero
      {glory-earned: glory-total, quests-done: quest-increment, 
       last-quest: block-height, legendary-claimed: (get legendary-claimed stats), 
       quest-chain: chain-length})))

(define-public (complete-quest (reward uint) (quest-type (optional (string-ascii 64))))
  (begin
    (asserts! (var-get realm-status) ERR-REALM-CLOSED)
    (asserts! (> reward u0) ERR-NULL-QUEST)
    (asserts! (>= reward (var-get quest-difficulty)) ERR-QUEST-TOO-EASY)
    (try! (stx-transfer? reward tx-sender (as-contract tx-sender)))
    (var-set realm-glory (+ (var-get realm-glory) reward))
    (advance-progress tx-sender reward)
    (try! (ft-mint? glory-points reward tx-sender))
    (map-set quest-history (var-get quest-sequence)
      {hero: tx-sender, reward: reward, completed-at: block-height, 
       trophy-id: (var-get quest-sequence), quest-type: quest-type})
    (var-set quest-sequence (+ (var-get quest-sequence) u1))
    (if (is-eq (get quests-done (load-adventurer tx-sender)) u1)
        (var-set adventurer-count (+ (var-get adventurer-count) u1)) true)
    (ok true)))

(define-public (claim-legendary-status)
  (let ((stats (load-adventurer tx-sender)))
    (begin
      (asserts! (var-get realm-status) ERR-REALM-CLOSED)
      (asserts! (>= (get glory-earned stats) 
        (* (var-get quest-difficulty) legendary-requirement)) ERR-WEAK-ADVENTURER)
      (asserts! (not (get legendary-claimed stats)) ERR-LEGENDARY-OBTAINED)
      (map-set adventurer-stats tx-sender (merge stats {legendary-claimed: true}))
      (try! (ft-mint? glory-points 
        (/ (get glory-earned stats) glory-multiplier) tx-sender))
      (ok true))))

(define-public (set-difficulty (new-difficulty uint))
  (begin
    (asserts! (is-guild-master) ERR-FORBIDDEN)
    (asserts! (> new-difficulty u0) ERR-NULL-QUEST)
    (var-set quest-difficulty new-difficulty)
    (ok true)))

(define-public (toggle-realm)
  (begin
    (asserts! (is-guild-master) ERR-FORBIDDEN)
    (var-set realm-status (not (var-get realm-status)))
    (ok true)))

(define-public (guild-withdrawal (treasure uint))
  (begin
    (asserts! (is-guild-master) ERR-FORBIDDEN)
    (asserts! (> treasure u0) ERR-NULL-QUEST)
    (try! (as-contract (stx-transfer? treasure tx-sender guild-master)))
    (ok true)))

;; NEW FUNCTION 1: Consume glory points for temporary power-up
(define-public (activate-powerup (glory-cost uint))
  (let ((stats (load-adventurer tx-sender))
        (last-powerup (default-to u0 (map-get? powerup-tracker tx-sender))))
    (begin
      (asserts! (var-get realm-status) ERR-REALM-CLOSED)
      (asserts! (> glory-cost u0) ERR-NULL-QUEST)
      (asserts! (>= (ft-get-balance glory-points tx-sender) glory-cost) 
        ERR-INSUFFICIENT-GLORY)
      (asserts! (>= (- block-height last-powerup) powerup-cooldown) 
        ERR-COOLDOWN-ACTIVE)
      (try! (ft-burn? glory-points glory-cost tx-sender))
      (map-set powerup-tracker tx-sender block-height)
      (ok {activated: true, cooldown-until: (+ block-height powerup-cooldown)}))))

;; NEW FUNCTION 2: Create adventuring party for cooperative quests
(define-public (create-party (members (list 5 principal)))
  (let ((party-id (var-get party-counter))
        (member-count (len members)))
    (begin
      (asserts! (var-get realm-status) ERR-REALM-CLOSED)
      (asserts! (<= member-count max-party-size) ERR-PARTY-FULL)
      (asserts! (is-none (map-get? adventurer-party tx-sender)) ERR-EXECUTION-ERROR)
      (map-set party-roster party-id
        {leader: tx-sender, members: members, 
         created-at: block-height, total-glory: u0})
      (map-set adventurer-party tx-sender party-id)
      (var-set party-counter (+ party-id u1))
      (ok party-id))))

;; NEW FUNCTION 3: Distribute rewards among party members
(define-public (distribute-party-rewards (party-id uint) (total-reward uint))
  (let ((party (unwrap! (map-get? party-roster party-id) ERR-NO-RECORD))
        (member-count (len (get members party)))
        (share (/ total-reward member-count)))
    (begin
      (asserts! (is-eq tx-sender (get leader party)) ERR-NOT-PARTY-LEADER)
      (asserts! (var-get realm-status) ERR-REALM-CLOSED)
      (asserts! (> total-reward u0) ERR-NULL-QUEST)
      (try! (ft-mint? glory-points total-reward (get leader party)))
      (map-set party-roster party-id 
        (merge party {total-glory: (+ (get total-glory party) total-reward)}))
      (ok {distributed: true, per-member: share, total: total-reward}))))

;; NEW FUNCTION 4: Check and retrieve leaderboard rankings
(define-public (get-leaderboard-rank (hero principal))
  (let ((stats (load-adventurer hero))
        (glory (get glory-earned stats))
        (quests (get quests-done stats))
        (chain (get quest-chain stats)))
    (ok {
      hero: hero,
      glory-earned: glory,
      quests-completed: quests,
      current-chain: chain,
      legendary-status: (get legendary-claimed stats),
      rank-score: (+ glory (* quests u1000) (* chain u500))
    })))

(define-read-only (hero-profile (hero principal))
  (match (map-get? adventurer-stats hero)
    data (ok data)
    ERR-NO-RECORD))

(define-read-only (quest-info (id uint))
  (match (map-get? quest-history id)
    record (ok record)
    ERR-NO-RECORD))

(define-read-only (realm-statistics)
  (ok {total-glory: (var-get realm-glory),
       adventurers: (var-get adventurer-count),
       difficulty: (var-get quest-difficulty),
       open: (var-get realm-status),
       total-quests: (var-get quest-sequence)}))

(define-read-only (get-party-info (party-id uint))
  (match (map-get? party-roster party-id)
    party (ok party)
    ERR-NO-RECORD))

(define-read-only (get-powerup-cooldown (hero principal))
  (let ((last-use (default-to u0 (map-get? powerup-tracker hero))))
    (ok {
      last-activation: last-use,
      blocks-remaining: (if (>= (- block-height last-use) powerup-cooldown)
                          u0
                          (- powerup-cooldown (- block-height last-use)))
    })))

(define-read-only (get-glory-balance (hero principal))
  (ok (ft-get-balance glory-points hero)))