;; title: photovoltaic-key-integration
;; version: 1.0.0
;; summary: Solar energy harvesting system for clarinet keys
;; description: Manages microscopic solar cells embedded in clarinet keys,
;;              harvesting light energy and powering integrated electronics

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_KEY_ID (err u101))
(define-constant ERR_INSUFFICIENT_ENERGY (err u102))
(define-constant ERR_SYSTEM_DISABLED (err u103))
(define-constant ERR_MAINTENANCE_MODE (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_TEMPERATURE_OUT_OF_RANGE (err u106))
(define-constant ERR_KEY_ALREADY_EXISTS (err u107))
(define-constant ERR_BATTERY_OVERLOAD (err u108))

(define-constant MAX_SOLAR_KEYS u17)
(define-constant MAX_ENERGY_CAPACITY u10000)
(define-constant MIN_OPERATING_TEMP -10)
(define-constant MAX_OPERATING_TEMP 50)
(define-constant ENERGY_HARVEST_RATE u5)
(define-constant BATTERY_DRAIN_RATE u2)

;; data vars
(define-data-var total-energy-stored uint u0)
(define-data-var system-enabled bool true)
(define-data-var maintenance-mode bool false)
(define-data-var ambient-temperature int 20)
(define-data-var light-intensity uint u100)
(define-data-var total-keys-installed uint u0)
(define-data-var energy-efficiency-rating uint u85)
(define-data-var last-maintenance-block uint u0)
(define-data-var system-uptime uint u0)

;; data maps
(define-map solar-keys
  { key-id: uint }
  {
    position: (string-ascii 20),
    energy-output: uint,
    installation-block: uint,
    maintenance-required: bool,
    operational-status: bool,
    solar-cell-efficiency: uint,
    energy-generated-total: uint,
    temperature-rating: int
  }
)

(define-map energy-consumption-log
  { timestamp: uint }
  {
    energy-consumed: uint,
    energy-generated: uint,
    net-energy-flow: int,
    system-load: uint
  }
)

(define-map key-performance-metrics
  { key-id: uint }
  {
    uptime-percentage: uint,
    average-output: uint,
    peak-output: uint,
    maintenance-count: uint,
    last-calibration: uint
  }
)

;; public functions
(define-public (install-solar-key (key-id uint) (position (string-ascii 20)) (efficiency uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< (var-get total-keys-installed) MAX_SOLAR_KEYS) ERR_INVALID_KEY_ID)
    (asserts! (is-none (map-get? solar-keys { key-id: key-id })) ERR_KEY_ALREADY_EXISTS)
    (asserts! (and (> efficiency u0) (<= efficiency u100)) ERR_INVALID_AMOUNT)
    
    (map-set solar-keys 
      { key-id: key-id }
      {
        position: position,
        energy-output: u0,
        installation-block: stacks-block-height,
        maintenance-required: false,
        operational-status: true,
        solar-cell-efficiency: efficiency,
        energy-generated-total: u0,
        temperature-rating: 25
      }
    )
    
    (map-set key-performance-metrics
      { key-id: key-id }
      {
        uptime-percentage: u100,
        average-output: u0,
        peak-output: u0,
        maintenance-count: u0,
        last-calibration: stacks-block-height
      }
    )
    
    (var-set total-keys-installed (+ (var-get total-keys-installed) u1))
    (ok key-id)
  )
)

(define-public (harvest-solar-energy (key-id uint) (light-level uint))
  (begin
    (asserts! (var-get system-enabled) ERR_SYSTEM_DISABLED)
    (asserts! (not (var-get maintenance-mode)) ERR_MAINTENANCE_MODE)
    (asserts! (> light-level u0) ERR_INVALID_AMOUNT)
    
    (let (
      (key-data (unwrap! (map-get? solar-keys { key-id: key-id }) ERR_INVALID_KEY_ID))
      (current-temp (var-get ambient-temperature))
      (efficiency (get solar-cell-efficiency key-data))
      (base-harvest (* light-level ENERGY_HARVEST_RATE))
      (temp-factor (if (and (>= current-temp MIN_OPERATING_TEMP) 
                           (<= current-temp MAX_OPERATING_TEMP)) u100 u50))
      (actual-harvest (/ (* (* base-harvest efficiency) temp-factor) u10000))
      (current-energy (var-get total-energy-stored))
    )
      (asserts! (get operational-status key-data) ERR_SYSTEM_DISABLED)
      (asserts! (< (+ current-energy actual-harvest) MAX_ENERGY_CAPACITY) ERR_BATTERY_OVERLOAD)
      
      ;; Update key energy output
      (map-set solar-keys 
        { key-id: key-id }
        (merge key-data {
          energy-output: (+ (get energy-output key-data) actual-harvest),
          energy-generated-total: (+ (get energy-generated-total key-data) actual-harvest)
        })
      )
      
      ;; Update system energy storage
      (var-set total-energy-stored (+ current-energy actual-harvest))
      
      ;; Log energy generation
      (map-set energy-consumption-log
        { timestamp: stacks-block-height }
        {
          energy-consumed: u0,
          energy-generated: actual-harvest,
          net-energy-flow: (to-int actual-harvest),
          system-load: (/ (* current-energy u100) MAX_ENERGY_CAPACITY)
        }
      )
      
      (ok actual-harvest)
    )
  )
)

(define-public (consume-energy (amount uint) (device-id uint))
  (begin
    (asserts! (var-get system-enabled) ERR_SYSTEM_DISABLED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (let (
      (current-energy (var-get total-energy-stored))
    )
      (asserts! (>= current-energy amount) ERR_INSUFFICIENT_ENERGY)
      
      ;; Update energy storage
      (var-set total-energy-stored (- current-energy amount))
      
      ;; Log energy consumption
      (map-set energy-consumption-log
        { timestamp: stacks-block-height }
        {
          energy-consumed: amount,
          energy-generated: u0,
          net-energy-flow: (- (to-int amount)),
          system-load: (/ (* (var-get total-energy-stored) u100) MAX_ENERGY_CAPACITY)
        }
      )
      
      (ok amount)
    )
  )
)

(define-public (calibrate-solar-key (key-id uint) (new-efficiency uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (> new-efficiency u0) (<= new-efficiency u100)) ERR_INVALID_AMOUNT)
    
    (let (
      (key-data (unwrap! (map-get? solar-keys { key-id: key-id }) ERR_INVALID_KEY_ID))
      (performance-data (unwrap! (map-get? key-performance-metrics { key-id: key-id }) ERR_INVALID_KEY_ID))
    )
      (map-set solar-keys 
        { key-id: key-id }
        (merge key-data {
          solar-cell-efficiency: new-efficiency,
          maintenance-required: false
        })
      )
      
      (map-set key-performance-metrics
        { key-id: key-id }
        (merge performance-data {
          last-calibration: stacks-block-height,
          maintenance-count: (+ (get maintenance-count performance-data) u1)
        })
      )
      
      (ok new-efficiency)
    )
  )
)

(define-public (set-system-temperature (temperature int))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= temperature MIN_OPERATING_TEMP) 
                   (<= temperature MAX_OPERATING_TEMP)) ERR_TEMPERATURE_OUT_OF_RANGE)
    
    (var-set ambient-temperature temperature)
    (ok temperature)
  )
)

(define-public (toggle-maintenance-mode)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (var-set maintenance-mode (not (var-get maintenance-mode)))
    (if (var-get maintenance-mode)
      (var-set last-maintenance-block stacks-block-height)
      (var-set system-uptime (+ (var-get system-uptime) 
                               (- stacks-block-height (var-get last-maintenance-block))))
    )
    
    (ok (var-get maintenance-mode))
  )
)

;; read only functions
(define-read-only (get-total-energy-stored)
  (var-get total-energy-stored)
)

(define-read-only (get-solar-key-info (key-id uint))
  (map-get? solar-keys { key-id: key-id })
)

(define-read-only (get-system-status)
  {
    enabled: (var-get system-enabled),
    maintenance-mode: (var-get maintenance-mode),
    temperature: (var-get ambient-temperature),
    total-energy: (var-get total-energy-stored),
    total-keys: (var-get total-keys-installed),
    efficiency-rating: (var-get energy-efficiency-rating),
    uptime: (var-get system-uptime)
  }
)

(define-read-only (get-key-performance (key-id uint))
  (map-get? key-performance-metrics { key-id: key-id })
)

(define-read-only (get-energy-log (timestamp uint))
  (map-get? energy-consumption-log { timestamp: timestamp })
)

(define-read-only (calculate-system-efficiency)
  (let (
    (total-keys (var-get total-keys-installed))
    (current-energy (var-get total-energy-stored))
    (capacity-ratio (/ (* current-energy u100) MAX_ENERGY_CAPACITY))
  )
    (if (> total-keys u0)
      (/ (+ capacity-ratio (var-get energy-efficiency-rating)) u2)
      u0
    )
  )
)

(define-read-only (get-temperature-efficiency-factor)
  (let (
    (temp (var-get ambient-temperature))
  )
    (if (and (>= temp MIN_OPERATING_TEMP) (<= temp MAX_OPERATING_TEMP))
      u100
      (if (< temp MIN_OPERATING_TEMP)
        (+ u50 (* (to-uint (- temp MIN_OPERATING_TEMP)) u2))
        (- u100 (* (to-uint (- temp MAX_OPERATING_TEMP)) u3))
      )
    )
  )
)

;; private functions
(define-private (update-key-performance (key-id uint) (energy-output uint))
  (let (
    (performance-data (unwrap-panic (map-get? key-performance-metrics { key-id: key-id })))
    (new-average (/ (+ (get average-output performance-data) energy-output) u2))
    (new-peak (if (> energy-output (get peak-output performance-data))
                 energy-output
                 (get peak-output performance-data)))
  )
    (map-set key-performance-metrics
      { key-id: key-id }
      (merge performance-data {
        average-output: new-average,
        peak-output: new-peak
      })
    )
    true
  )
)
