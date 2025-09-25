;; title: oxygen-generation-chamber
;; version: 1.0.0
;; summary: Photosynthetic oxygen generation system for enhanced breath control
;; description: Miniaturized chamber that converts CO2 from player's breath into pure oxygen,
;;              creating a self-replenishing air supply system for musical performance

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_CHAMBER_ID (err u201))
(define-constant ERR_INSUFFICIENT_CO2 (err u202))
(define-constant ERR_CHAMBER_DISABLED (err u203))
(define-constant ERR_MAINTENANCE_REQUIRED (err u204))
(define-constant ERR_INVALID_AMOUNT (err u205))
(define-constant ERR_PRESSURE_OUT_OF_RANGE (err u206))
(define-constant ERR_CHAMBER_ALREADY_EXISTS (err u207))
(define-constant ERR_OXYGEN_OVERFLOW (err u208))
(define-constant ERR_PHOTOSYNTHESIS_FAILURE (err u209))

(define-constant MAX_CHAMBERS u4)
(define-constant MAX_OXYGEN_CAPACITY u5000)
(define-constant MAX_CO2_CAPACITY u3000)
(define-constant MIN_OPERATING_PRESSURE 800)
(define-constant MAX_OPERATING_PRESSURE 1200)
(define-constant PHOTOSYNTHESIS_EFFICIENCY u75)
(define-constant CO2_TO_O2_RATIO u15)
(define-constant OPTIMAL_HUMIDITY u65)

;; data vars
(define-data-var total-oxygen-generated uint u0)
(define-data-var total-co2-processed uint u0)
(define-data-var system-active bool true)
(define-data-var maintenance-cycles uint u0)
(define-data-var air-pressure int 1013)
(define-data-var humidity-level uint u60)
(define-data-var chambers-installed uint u0)
(define-data-var photosynthesis-rate uint PHOTOSYNTHESIS_EFFICIENCY)
(define-data-var air-quality-index uint u85)
(define-data-var system-operational-hours uint u0)

;; data maps
(define-map oxygen-chambers
  { chamber-id: uint }
  {
    position: (string-ascii 25),
    oxygen-output: uint,
    co2-input: uint,
    installation-block: uint,
    maintenance-required: bool,
    operational-status: bool,
    photosynthetic-efficiency: uint,
    oxygen-purity: uint,
    chamber-pressure: int,
    last-cleaning: uint
  }
)

(define-map air-quality-log
  { timestamp: uint }
  {
    oxygen-level: uint,
    co2-level: uint,
    air-purity: uint,
    pressure-reading: int,
    humidity: uint,
    chamber-efficiency: uint
  }
)

(define-map chamber-performance
  { chamber-id: uint }
  {
    total-oxygen-produced: uint,
    total-co2-consumed: uint,
    efficiency-rating: uint,
    uptime-hours: uint,
    maintenance-count: uint,
    last-performance-check: uint,
    photosynthesis-cycles: uint
  }
)

(define-map breath-enhancement-metrics
  { session-id: uint }
  {
    initial-oxygen-level: uint,
    enhanced-oxygen-level: uint,
    breath-capacity-improvement: uint,
    session-duration: uint,
    player-satisfaction: uint
  }
)

;; public functions
(define-public (install-oxygen-chamber (chamber-id uint) (position (string-ascii 25)) (efficiency uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< (var-get chambers-installed) MAX_CHAMBERS) ERR_INVALID_CHAMBER_ID)
    (asserts! (is-none (map-get? oxygen-chambers { chamber-id: chamber-id })) ERR_CHAMBER_ALREADY_EXISTS)
    (asserts! (and (> efficiency u0) (<= efficiency u100)) ERR_INVALID_AMOUNT)
    
    (map-set oxygen-chambers 
      { chamber-id: chamber-id }
      {
        position: position,
        oxygen-output: u0,
        co2-input: u0,
        installation-block: stacks-block-height,
        maintenance-required: false,
        operational-status: true,
        photosynthetic-efficiency: efficiency,
        oxygen-purity: u95,
        chamber-pressure: (var-get air-pressure),
        last-cleaning: stacks-block-height
      }
    )
    
    (map-set chamber-performance
      { chamber-id: chamber-id }
      {
        total-oxygen-produced: u0,
        total-co2-consumed: u0,
        efficiency-rating: efficiency,
        uptime-hours: u0,
        maintenance-count: u0,
        last-performance-check: stacks-block-height,
        photosynthesis-cycles: u0
      }
    )
    
    (var-set chambers-installed (+ (var-get chambers-installed) u1))
    (ok chamber-id)
  )
)

(define-public (process-co2-to-oxygen (chamber-id uint) (co2-amount uint))
  (begin
    (asserts! (var-get system-active) ERR_CHAMBER_DISABLED)
    (asserts! (> co2-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= co2-amount MAX_CO2_CAPACITY) ERR_INVALID_AMOUNT)
    
    (let (
      (chamber-data (unwrap! (map-get? oxygen-chambers { chamber-id: chamber-id }) ERR_INVALID_CHAMBER_ID))
      (performance-data (unwrap! (map-get? chamber-performance { chamber-id: chamber-id }) ERR_INVALID_CHAMBER_ID))
      (current-pressure (var-get air-pressure))
      (efficiency (get photosynthetic-efficiency chamber-data))
      (humidity-factor (calculate-humidity-efficiency))
      (pressure-factor (calculate-pressure-efficiency current-pressure))
      (base-conversion (* co2-amount CO2_TO_O2_RATIO))
      (adjusted-conversion (/ (* (* (* base-conversion efficiency) humidity-factor) pressure-factor) u1000000))
      (oxygen-produced (/ (* adjusted-conversion u100) u100))
    )
      (asserts! (get operational-status chamber-data) ERR_CHAMBER_DISABLED)
      (asserts! (not (get maintenance-required chamber-data)) ERR_MAINTENANCE_REQUIRED)
      (asserts! (< (+ (var-get total-oxygen-generated) oxygen-produced) MAX_OXYGEN_CAPACITY) ERR_OXYGEN_OVERFLOW)
      
      ;; Update chamber data
      (map-set oxygen-chambers 
        { chamber-id: chamber-id }
        (merge chamber-data {
          oxygen-output: (+ (get oxygen-output chamber-data) oxygen-produced),
          co2-input: (+ (get co2-input chamber-data) co2-amount)
        })
      )
      
      ;; Update chamber performance
      (map-set chamber-performance
        { chamber-id: chamber-id }
        (merge performance-data {
          total-oxygen-produced: (+ (get total-oxygen-produced performance-data) oxygen-produced),
          total-co2-consumed: (+ (get total-co2-consumed performance-data) co2-amount),
          photosynthesis-cycles: (+ (get photosynthesis-cycles performance-data) u1)
        })
      )
      
      ;; Update system totals
      (var-set total-oxygen-generated (+ (var-get total-oxygen-generated) oxygen-produced))
      (var-set total-co2-processed (+ (var-get total-co2-processed) co2-amount))
      
      ;; Log air quality
      (map-set air-quality-log
        { timestamp: stacks-block-height }
        {
          oxygen-level: oxygen-produced,
          co2-level: co2-amount,
          air-purity: (get oxygen-purity chamber-data),
          pressure-reading: current-pressure,
          humidity: (var-get humidity-level),
          chamber-efficiency: efficiency
        }
      )
      
      (ok oxygen-produced)
    )
  )
)

(define-public (enhance-breath-session (session-id uint) (initial-oxygen uint))
  (begin
    (asserts! (var-get system-active) ERR_CHAMBER_DISABLED)
    (asserts! (> initial-oxygen u0) ERR_INVALID_AMOUNT)
    
    (let (
      (total-oxygen (var-get total-oxygen-generated))
      (enhancement-factor (calculate-breath-enhancement initial-oxygen))
      (enhanced-oxygen (+ initial-oxygen enhancement-factor))
      (capacity-improvement (/ (* enhancement-factor u100) initial-oxygen))
    )
      (asserts! (> total-oxygen u100) ERR_INSUFFICIENT_CO2)
      
      (map-set breath-enhancement-metrics
        { session-id: session-id }
        {
          initial-oxygen-level: initial-oxygen,
          enhanced-oxygen-level: enhanced-oxygen,
          breath-capacity-improvement: capacity-improvement,
          session-duration: u60,
          player-satisfaction: u90
        }
      )
      
      ;; Consume oxygen from reserves
      (var-set total-oxygen-generated (- total-oxygen enhancement-factor))
      
      (ok enhanced-oxygen)
    )
  )
)

(define-public (calibrate-chamber (chamber-id uint) (new-efficiency uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (> new-efficiency u0) (<= new-efficiency u100)) ERR_INVALID_AMOUNT)
    
    (let (
      (chamber-data (unwrap! (map-get? oxygen-chambers { chamber-id: chamber-id }) ERR_INVALID_CHAMBER_ID))
      (performance-data (unwrap! (map-get? chamber-performance { chamber-id: chamber-id }) ERR_INVALID_CHAMBER_ID))
    )
      (map-set oxygen-chambers 
        { chamber-id: chamber-id }
        (merge chamber-data {
          photosynthetic-efficiency: new-efficiency,
          maintenance-required: false,
          last-cleaning: stacks-block-height
        })
      )
      
      (map-set chamber-performance
        { chamber-id: chamber-id }
        (merge performance-data {
          efficiency-rating: new-efficiency,
          maintenance-count: (+ (get maintenance-count performance-data) u1),
          last-performance-check: stacks-block-height
        })
      )
      
      (var-set maintenance-cycles (+ (var-get maintenance-cycles) u1))
      (ok new-efficiency)
    )
  )
)

(define-public (set-environmental-conditions (pressure int) (humidity uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= pressure MIN_OPERATING_PRESSURE) 
                   (<= pressure MAX_OPERATING_PRESSURE)) ERR_PRESSURE_OUT_OF_RANGE)
    (asserts! (<= humidity u100) ERR_INVALID_AMOUNT)
    
    (var-set air-pressure pressure)
    (var-set humidity-level humidity)
    (var-set air-quality-index (calculate-air-quality-index pressure humidity))
    
    (ok { pressure: pressure, humidity: humidity })
  )
)

(define-public (perform-chamber-maintenance (chamber-id uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (let (
      (chamber-data (unwrap! (map-get? oxygen-chambers { chamber-id: chamber-id }) ERR_INVALID_CHAMBER_ID))
      (performance-data (unwrap! (map-get? chamber-performance { chamber-id: chamber-id }) ERR_INVALID_CHAMBER_ID))
    )
      (map-set oxygen-chambers 
        { chamber-id: chamber-id }
        (merge chamber-data {
          maintenance-required: false,
          oxygen-purity: u98,
          last-cleaning: stacks-block-height
        })
      )
      
      (map-set chamber-performance
        { chamber-id: chamber-id }
        (merge performance-data {
          maintenance-count: (+ (get maintenance-count performance-data) u1),
          efficiency-rating: u95
        })
      )
      
      (ok true)
    )
  )
)

;; read only functions
(define-read-only (get-total-oxygen-generated)
  (var-get total-oxygen-generated)
)

(define-read-only (get-chamber-info (chamber-id uint))
  (map-get? oxygen-chambers { chamber-id: chamber-id })
)

(define-read-only (get-system-status)
  {
    active: (var-get system-active),
    total-oxygen: (var-get total-oxygen-generated),
    total-co2-processed: (var-get total-co2-processed),
    chambers-count: (var-get chambers-installed),
    air-pressure: (var-get air-pressure),
    humidity: (var-get humidity-level),
    air-quality: (var-get air-quality-index),
    operational-hours: (var-get system-operational-hours)
  }
)

(define-read-only (get-chamber-performance (chamber-id uint))
  (map-get? chamber-performance { chamber-id: chamber-id })
)

(define-read-only (get-air-quality-log (timestamp uint))
  (map-get? air-quality-log { timestamp: timestamp })
)

(define-read-only (get-breath-enhancement-data (session-id uint))
  (map-get? breath-enhancement-metrics { session-id: session-id })
)

(define-read-only (calculate-system-efficiency)
  (let (
    (total-chambers (var-get chambers-installed))
    (oxygen-capacity-ratio (/ (* (var-get total-oxygen-generated) u100) MAX_OXYGEN_CAPACITY))
    (air-quality (var-get air-quality-index))
  )
    (if (> total-chambers u0)
      (/ (+ oxygen-capacity-ratio air-quality) u2)
      u0
    )
  )
)

(define-read-only (calculate-breath-enhancement (initial-oxygen uint))
  (let (
    (system-efficiency (calculate-system-efficiency))
    (oxygen-available (var-get total-oxygen-generated))
    (enhancement-base (/ (* initial-oxygen system-efficiency) u100))
  )
    (if (> oxygen-available enhancement-base)
      enhancement-base
      (/ oxygen-available u2)
    )
  )
)

;; private functions
(define-private (calculate-humidity-efficiency)
  (let (
    (current-humidity (var-get humidity-level))
    (optimal-humidity OPTIMAL_HUMIDITY)
  )
    (if (is-eq current-humidity optimal-humidity)
      u100
      (if (> current-humidity optimal-humidity)
        (- u100 (* (- current-humidity optimal-humidity) u2))
        (- u100 (* (- optimal-humidity current-humidity) u1))
      )
    )
  )
)

(define-private (calculate-pressure-efficiency (pressure int))
  (let (
    (optimal-pressure 1013)
  )
    (if (and (>= pressure MIN_OPERATING_PRESSURE) (<= pressure MAX_OPERATING_PRESSURE))
      (if (is-eq pressure optimal-pressure)
        u100
        (- u100 (* (to-uint (abs (- pressure optimal-pressure))) u1))
      )
      u50
    )
  )
)

(define-private (calculate-air-quality-index (pressure int) (humidity uint))
  (let (
    (pressure-score (calculate-pressure-efficiency pressure))
    (humidity-score (calculate-humidity-efficiency))
    (oxygen-score (/ (* (var-get total-oxygen-generated) u100) MAX_OXYGEN_CAPACITY))
  )
    (/ (+ pressure-score (+ humidity-score oxygen-score)) u3)
  )
)

(define-private (abs (value int))
  (if (< value 0) (- value) value)
)
