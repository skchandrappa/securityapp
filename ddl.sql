-- Target: MySQL 8.0+
SET NAMES utf8mb4;
SET sql_mode = 'STRICT_ALL_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';
SET time_zone = '+00:00';

-- ===================================================================
-- UTIL: enumerations via ENUMs (tweak as needed)
-- ===================================================================

-- user_type: 'customer','guard','admin'
-- user status: 'active','suspended','deleted'
-- background_check_status: 'pending','clear','expired','failed'
-- job status: 'draft','open','filled','in_progress','completed','cancelled'
-- pricing_model: 'hourly','fixed'
-- candidate status: 'invited','applied','accepted','declined','expired'
-- assignment status: 'assigned','checked_in','in_progress','completed','no_show','cancelled'
-- attendance event: 'check_in','pause','resume','check_out'
-- payment status: 'authorized','captured','failed','refunded'
-- invoice status: 'draft','open','paid','void','refunded'
-- payout status: 'pending','paid','failed'
-- ledger type: 'charge','fee','platform_cut','tip','refund','payout','hold','release'
-- notification channel: 'push','email','sms','inapp'
-- service_areas.type: 'radius','polygon'
-- calendar_events.event_type: 'assignment','time_off','other'

-- ===================================================================
-- CORE / AUTH
-- ===================================================================

CREATE TABLE users (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  email            VARCHAR(320) NOT NULL,
  phone            VARCHAR(32)  NULL,
  user_type        ENUM('customer','guard','admin') NOT NULL,
  status           ENUM('active','suspended','deleted') NOT NULL DEFAULT 'active',
  created_at       DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at       DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email),
  UNIQUE KEY uq_users_phone (phone),
  KEY ix_users_user_type (user_type),
  KEY ix_users_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE roles (
  id    BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name  VARCHAR(100) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_roles_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE user_roles (
  user_id BIGINT UNSIGNED NOT NULL,
  role_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id, role_id),
  CONSTRAINT fk_user_roles_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_user_roles_role FOREIGN KEY (role_id) REFERENCES roles(id) ON DELETE CASCADE,
  KEY ix_user_roles_role (role_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE auth_credentials (
  user_id              BIGINT UNSIGNED NOT NULL,
  password_hash        VARBINARY(255) NOT NULL,
  mfa_enabled          TINYINT(1) NOT NULL DEFAULT 0,
  password_updated_at  DATETIME(3) NULL,
  PRIMARY KEY (user_id),
  CONSTRAINT fk_auth_credentials_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE oauth_accounts (
  id                BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id           BIGINT UNSIGNED NOT NULL,
  provider          VARCHAR(50) NOT NULL,
  provider_user_id  VARCHAR(191) NOT NULL,
  linked_at         DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_oauth_provider_user (provider, provider_user_id),
  KEY ix_oauth_user (user_id),
  CONSTRAINT fk_oauth_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE sessions (
  id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id             BIGINT UNSIGNED NOT NULL,
  refresh_token_hash  VARBINARY(255) NOT NULL,
  ip                  VARBINARY(16) NULL,
  user_agent          VARCHAR(255) NULL,
  expires_at          DATETIME(3) NOT NULL,
  created_at          DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_sessions_refresh (refresh_token_hash),
  KEY ix_sessions_user (user_id),
  KEY ix_sessions_expires (expires_at),
  CONSTRAINT fk_sessions_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE devices (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id     BIGINT UNSIGNED NOT NULL,
  platform    VARCHAR(30) NOT NULL,
  push_token  VARCHAR(255) NOT NULL,
  last_seen_at DATETIME(3) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_devices_push_token (push_token),
  KEY ix_devices_user (user_id),
  CONSTRAINT fk_devices_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- ADDRESSES / GEO
-- ===================================================================

CREATE TABLE addresses (
  id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  line1        VARCHAR(150) NOT NULL,
  line2        VARCHAR(150) NULL,
  city         VARCHAR(100) NOT NULL,
  state        VARCHAR(100) NULL,
  postal_code  VARCHAR(20)  NULL,
  country      VARCHAR(2)   NOT NULL,
  lat          DECIMAL(9,6) NULL,
  lng          DECIMAL(9,6) NULL,
  location     POINT SRID 4326 NULL,
  PRIMARY KEY (id),
  SPATIAL KEY sx_addresses_location (location),
  KEY ix_addresses_country (country),
  KEY ix_addresses_postal (postal_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- PROFILES & BROWSE
-- ===================================================================

CREATE TABLE guard_profile (
  user_id                   BIGINT UNSIGNED NOT NULL,
  first_name                VARCHAR(100) NOT NULL,
  last_name                 VARCHAR(100) NOT NULL,
  dob                       DATE NULL,
  photo_url                 VARCHAR(500) NULL,
  bio                       TEXT NULL,
  years_experience          TINYINT UNSIGNED NULL,
  license_number            VARCHAR(100) NULL,
  background_check_status   ENUM('pending','clear','expired','failed') NOT NULL DEFAULT 'pending',
  hourly_rate               DECIMAL(10,2) NULL,
  service_radius_km         DECIMAL(6,2) NULL,
  home_base_address_id      BIGINT UNSIGNED NULL,
  rating_avg                DECIMAL(3,2) NOT NULL DEFAULT 0.00,
  rating_count              INT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id),
  KEY ix_guard_rate (hourly_rate),
  KEY ix_guard_rating (rating_avg, rating_count),
  KEY ix_guard_bcheck (background_check_status),
  KEY ix_guard_home_base (home_base_address_id),
  CONSTRAINT fk_guard_profile_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_guard_home_address FOREIGN KEY (home_base_address_id) REFERENCES addresses(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE guard_certifications (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  guard_user_id  BIGINT UNSIGNED NOT NULL,
  cert_type      VARCHAR(120) NOT NULL,
  issuer         VARCHAR(120) NULL,
  issued_on      DATE NULL,
  expires_on     DATE NULL,
  credential_url VARCHAR(500) NULL,
  PRIMARY KEY (id),
  KEY ix_gc_guard (guard_user_id),
  KEY ix_gc_exp (expires_on),
  CONSTRAINT fk_gc_guard FOREIGN KEY (guard_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE guard_skills (
  guard_user_id  BIGINT UNSIGNED NOT NULL,
  skill          VARCHAR(100) NOT NULL,
  PRIMARY KEY (guard_user_id, skill),
  CONSTRAINT fk_gs_guard FOREIGN KEY (guard_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE guard_languages (
  guard_user_id  BIGINT UNSIGNED NOT NULL,
  language_code  VARCHAR(10) NOT NULL, -- e.g., 'en','es'
  PRIMARY KEY (guard_user_id, language_code),
  CONSTRAINT fk_gl_guard FOREIGN KEY (guard_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE service_areas (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  guard_user_id    BIGINT UNSIGNED NOT NULL,
  type             ENUM('radius','polygon') NOT NULL,
  radius_km        DECIMAL(6,2) NULL,
  polygon_geo      POLYGON SRID 4326 NULL,
  PRIMARY KEY (id),
  KEY ix_sa_guard (guard_user_id),
  SPATIAL KEY sx_sa_polygon (polygon_geo),
  CONSTRAINT fk_sa_guard FOREIGN KEY (guard_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CHECK ((type <> 'radius') OR (radius_km IS NOT NULL)),
  CHECK ((type <> 'polygon') OR (polygon_geo IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE customer_profile (
  user_id                    BIGINT UNSIGNED NOT NULL,
  display_name               VARCHAR(150) NOT NULL,
  organization_name          VARCHAR(200) NULL,
  billing_address_id         BIGINT UNSIGNED NULL,
  default_payment_method_id  BIGINT UNSIGNED NULL,
  PRIMARY KEY (user_id),
  KEY ix_cp_billing_addr (billing_address_id),
  KEY ix_cp_default_pm (default_payment_method_id),
  CONSTRAINT fk_cp_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_cp_billing FOREIGN KEY (billing_address_id) REFERENCES addresses(id) ON DELETE SET NULL
  -- fk to payment_methods added after payment_methods table is created
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE customer_locations (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  customer_id   BIGINT UNSIGNED NOT NULL,
  name          VARCHAR(150) NOT NULL,
  address_id    BIGINT UNSIGNED NOT NULL,
  notes         VARCHAR(500) NULL,
  PRIMARY KEY (id),
  KEY ix_cl_customer (customer_id),
  KEY ix_cl_address (address_id),
  CONSTRAINT fk_cl_customer FOREIGN KEY (customer_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_cl_address FOREIGN KEY (address_id) REFERENCES addresses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- JOBS / MATCHING / ASSIGNMENTS
-- ===================================================================

CREATE TABLE jobs (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  customer_id        BIGINT UNSIGNED NOT NULL,
  service_type       VARCHAR(100) NOT NULL,
  start_at           DATETIME(3) NOT NULL,
  end_at             DATETIME(3) NOT NULL,
  site_location_id   BIGINT UNSIGNED NOT NULL,
  status             ENUM('draft','open','filled','in_progress','completed','cancelled') NOT NULL DEFAULT 'draft',
  headcount_required INT UNSIGNED NOT NULL DEFAULT 1,
  pricing_model      ENUM('hourly','fixed') NOT NULL,
  hourly_rate        DECIMAL(10,2) NULL,
  fixed_fee          DECIMAL(10,2) NULL,
  min_cert_level     VARCHAR(100) NULL,
  notes              TEXT NULL,
  created_at         DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_jobs_customer_status (customer_id, status),
  KEY ix_jobs_start (start_at),
  KEY ix_jobs_site (site_location_id),
  CONSTRAINT fk_jobs_customer FOREIGN KEY (customer_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_jobs_site FOREIGN KEY (site_location_id) REFERENCES customer_locations(id) ON DELETE RESTRICT,
  CHECK ((pricing_model <> 'hourly') OR (hourly_rate IS NOT NULL)),
  CHECK ((pricing_model <> 'fixed') OR (fixed_fee IS NOT NULL)),
  CHECK (start_at < end_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE job_requirements (
  id       BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  job_id   BIGINT UNSIGNED NOT NULL,
  type     ENUM('skill','certification','language','clearance') NOT NULL,
  value    VARCHAR(150) NOT NULL,
  PRIMARY KEY (id),
  KEY ix_jr_job (job_id),
  CONSTRAINT fk_jr_job FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE job_candidates (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  job_id      BIGINT UNSIGNED NOT NULL,
  guard_id    BIGINT UNSIGNED NOT NULL,
  source      ENUM('invite','auto-match','bid') NOT NULL,
  status      ENUM('invited','applied','accepted','declined','expired') NOT NULL,
  created_at  DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  responded_at DATETIME(3) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_job_guard (job_id, guard_id),
  KEY ix_jc_job_status (job_id, status),
  KEY ix_jc_guard (guard_id),
  CONSTRAINT fk_jc_job FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE,
  CONSTRAINT fk_jc_guard FOREIGN KEY (guard_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE assignments (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  job_id         BIGINT UNSIGNED NOT NULL,
  guard_id       BIGINT UNSIGNED NOT NULL,
  status         ENUM('assigned','checked_in','in_progress','completed','no_show','cancelled') NOT NULL DEFAULT 'assigned',
  check_in_at    DATETIME(3) NULL,
  check_out_at   DATETIME(3) NULL,
  hours_worked   DECIMAL(7,2) NULL,
  guard_pay_rate DECIMAL(10,2) NULL,
  created_at     DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_assignment (job_id, guard_id),
  KEY ix_assign_guard_status (guard_id, status),
  KEY ix_assign_job (job_id),
  CONSTRAINT fk_assign_job FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE,
  CONSTRAINT fk_assign_guard FOREIGN KEY (guard_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE attendance_events (
  id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  assignment_id   BIGINT UNSIGNED NOT NULL,
  event_type      ENUM('check_in','pause','resume','check_out') NOT NULL,
  event_at        DATETIME(3) NOT NULL,
  lat             DECIMAL(9,6) NULL,
  lng             DECIMAL(9,6) NULL,
  source          ENUM('gps','manual') NOT NULL,
  PRIMARY KEY (id),
  KEY ix_att_assignment (assignment_id),
  KEY ix_att_time (event_at),
  CONSTRAINT fk_att_assignment FOREIGN KEY (assignment_id) REFERENCES assignments(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- SCHEDULING
-- ===================================================================

CREATE TABLE guard_availability (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  guard_user_id  BIGINT UNSIGNED NOT NULL,
  day_of_week    TINYINT UNSIGNED NOT NULL, -- 0=Sun ... 6=Sat
  start_time     TIME NOT NULL,
  end_time       TIME NOT NULL,
  timezone       VARCHAR(64) NOT NULL,
  PRIMARY KEY (id),
  KEY ix_ga_guard_day (guard_user_id, day_of_week),
  CONSTRAINT fk_ga_guard FOREIGN KEY (guard_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CHECK (day_of_week BETWEEN 0 AND 6),
  CHECK (start_time < end_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE guard_time_off (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  guard_user_id  BIGINT UNSIGNED NOT NULL,
  start_at       DATETIME(3) NOT NULL,
  end_at         DATETIME(3) NOT NULL,
  reason         VARCHAR(255) NULL,
  PRIMARY KEY (id),
  KEY ix_gto_guard (guard_user_id),
  KEY ix_gto_range (start_at, end_at),
  CONSTRAINT fk_gto_guard FOREIGN KEY (guard_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CHECK (start_at < end_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE calendar_events (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id       BIGINT UNSIGNED NOT NULL,
  event_type    ENUM('assignment','time_off','other') NOT NULL,
  starts_at     DATETIME(3) NOT NULL,
  ends_at       DATETIME(3) NOT NULL,
  title         VARCHAR(200) NOT NULL,
  related_table VARCHAR(64) NULL,
  related_id    BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  KEY ix_cal_user (user_id),
  KEY ix_cal_range (starts_at, ends_at),
  CONSTRAINT fk_cal_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CHECK (starts_at < ends_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- REVIEWS
-- ===================================================================

CREATE TABLE reviews (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  from_user_id   BIGINT UNSIGNED NOT NULL,
  to_user_id     BIGINT UNSIGNED NOT NULL,
  job_id         BIGINT UNSIGNED NOT NULL,
  rating         TINYINT UNSIGNED NOT NULL,
  comment        TEXT NULL,
  created_at     DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_review_once (from_user_id, to_user_id, job_id),
  KEY ix_reviews_to_user (to_user_id),
  CONSTRAINT fk_reviews_from FOREIGN KEY (from_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_reviews_to FOREIGN KEY (to_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_reviews_job FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE,
  CHECK (rating BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- PAYMENTS / INVOICING / LEDGER
-- ===================================================================

CREATE TABLE payment_methods (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id            BIGINT UNSIGNED NOT NULL, -- typically customer
  provider           VARCHAR(50) NOT NULL,     -- e.g., 'ppcp','stripe','adyen'
  type               ENUM('card','bank','pp') NOT NULL,
  brand              VARCHAR(30) NULL,
  last4              VARCHAR(4)  NULL,
  token_ref          VARCHAR(191) NOT NULL,
  expires_mm         TINYINT UNSIGNED NULL,
  expires_yy         SMALLINT UNSIGNED NULL,
  billing_address_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_pm_token (token_ref),
  KEY ix_pm_user (user_id),
  KEY ix_pm_billing_address (billing_address_id),
  CONSTRAINT fk_pm_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_pm_billing FOREIGN KEY (billing_address_id) REFERENCES addresses(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Now that payment_methods exists, wire customer_profile.default_payment_method_id
ALTER TABLE customer_profile
  ADD CONSTRAINT fk_cp_default_pm
    FOREIGN KEY (default_payment_method_id) REFERENCES payment_methods(id) ON DELETE SET NULL;

CREATE TABLE invoices (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  job_id      BIGINT UNSIGNED NOT NULL,
  customer_id BIGINT UNSIGNED NOT NULL,
  subtotal    DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  fees        DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  tax         DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  tips        DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  total       DECIMAL(12,2) NOT NULL,
  currency    CHAR(3) NOT NULL,
  issued_at   DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  due_at      DATETIME(3) NULL,
  status      ENUM('draft','open','paid','void','refunded') NOT NULL DEFAULT 'open',
  PRIMARY KEY (id),
  UNIQUE KEY uq_invoice_job (job_id),
  KEY ix_invoices_customer (customer_id),
  KEY ix_invoices_status (status),
  CONSTRAINT fk_invoices_job FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE RESTRICT,
  CONSTRAINT fk_invoices_customer FOREIGN KEY (customer_id) REFERENCES users(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE payments (
  id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  invoice_id          BIGINT UNSIGNED NOT NULL,
  customer_id         BIGINT UNSIGNED NOT NULL,
  amount              DECIMAL(12,2) NOT NULL,
  currency            CHAR(3) NOT NULL,
  status              ENUM('authorized','captured','failed','refunded') NOT NULL,
  provider            VARCHAR(50) NOT NULL,
  provider_payment_id VARCHAR(191) NULL,
  authorized_at       DATETIME(3) NULL,
  captured_at         DATETIME(3) NULL,
  failure_code        VARCHAR(100) NULL,
  PRIMARY KEY (id),
  KEY ix_payments_invoice (invoice_id),
  KEY ix_payments_customer (customer_id),
  KEY ix_payments_status (status),
  CONSTRAINT fk_payments_invoice FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE RESTRICT,
  CONSTRAINT fk_payments_customer FOREIGN KEY (customer_id) REFERENCES users(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE refunds (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  payment_id         BIGINT UNSIGNED NOT NULL,
  amount             DECIMAL(12,2) NOT NULL,
  currency           CHAR(3) NOT NULL,
  reason             VARCHAR(255) NULL,
  provider_refund_id VARCHAR(191) NULL,
  refunded_at        DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_refunds_payment (payment_id),
  CONSTRAINT fk_refunds_payment FOREIGN KEY (payment_id) REFERENCES payments(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE payouts (
  id                  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  guard_id            BIGINT UNSIGNED NOT NULL,
  amount              DECIMAL(12,2) NOT NULL,
  currency            CHAR(3) NOT NULL,
  status              ENUM('pending','paid','failed') NOT NULL DEFAULT 'pending',
  provider            VARCHAR(50) NOT NULL,
  provider_payout_id  VARCHAR(191) NULL,
  paid_at             DATETIME(3) NULL,
  PRIMARY KEY (id),
  KEY ix_payouts_guard (guard_id),
  KEY ix_payouts_status (status),
  CONSTRAINT fk_payouts_guard FOREIGN KEY (guard_id) REFERENCES users(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE ledger_transactions (
  id                   BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id              BIGINT UNSIGNED NOT NULL,
  counterparty_user_id BIGINT UNSIGNED NULL,
  type                 ENUM('charge','fee','platform_cut','tip','refund','payout','hold','release') NOT NULL,
  amount               DECIMAL(12,2) NOT NULL,
  currency             CHAR(3) NOT NULL,
  related_invoice_id   BIGINT UNSIGNED NULL,
  related_payment_id   BIGINT UNSIGNED NULL,
  related_payout_id    BIGINT UNSIGNED NULL,
  created_at           DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_lt_user (user_id),
  KEY ix_lt_invoice (related_invoice_id),
  KEY ix_lt_payment (related_payment_id),
  KEY ix_lt_payout (related_payout_id),
  CONSTRAINT fk_lt_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE RESTRICT,
  CONSTRAINT fk_lt_counterparty FOREIGN KEY (counterparty_user_id) REFERENCES users(id) ON DELETE SET NULL,
  CONSTRAINT fk_lt_invoice FOREIGN KEY (related_invoice_id) REFERENCES invoices(id) ON DELETE SET NULL,
  CONSTRAINT fk_lt_payment FOREIGN KEY (related_payment_id) REFERENCES payments(id) ON DELETE SET NULL,
  CONSTRAINT fk_lt_payout FOREIGN KEY (related_payout_id) REFERENCES payouts(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE tips (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  assignment_id BIGINT UNSIGNED NOT NULL,
  payment_id    BIGINT UNSIGNED NOT NULL,
  amount        DECIMAL(12,2) NOT NULL,
  currency      CHAR(3) NOT NULL,
  created_at    DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_tips_assignment (assignment_id),
  KEY ix_tips_payment (payment_id),
  CONSTRAINT fk_tips_assignment FOREIGN KEY (assignment_id) REFERENCES assignments(id) ON DELETE CASCADE,
  CONSTRAINT fk_tips_payment FOREIGN KEY (payment_id) REFERENCES payments(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===================================================================
-- NOTIFICATIONS / SUPPORT / AUDIT / DOCS
-- ===================================================================

CREATE TABLE notifications (
  id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id      BIGINT UNSIGNED NOT NULL,
  channel      ENUM('push','email','sms','inapp') NOT NULL,
  template     VARCHAR(100) NOT NULL,
  payload_json JSON NULL,
  sent_at      DATETIME(3) NULL,
  status       VARCHAR(30) NULL,
  PRIMARY KEY (id),
  KEY ix_notif_user (user_id),
  KEY ix_notif_sent (sent_at),
  CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE support_tickets (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_by_user_id BIGINT UNSIGNED NOT NULL,
  job_id             BIGINT UNSIGNED NULL,
  subject            VARCHAR(200) NOT NULL,
  status             VARCHAR(30) NOT NULL,
  created_at         DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  closed_at          DATETIME(3) NULL,
  PRIMARY KEY (id),
  KEY ix_st_creator (created_by_user_id),
  KEY ix_st_job (job_id),
  CONSTRAINT fk_st_creator FOREIGN KEY (created_by_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_st_job FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE audit_log (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  actor_user_id BIGINT UNSIGNED NOT NULL,
  action        VARCHAR(120) NOT NULL,
  entity_table  VARCHAR(64) NOT NULL,
  entity_id     BIGINT UNSIGNED NOT NULL,
  before_json   JSON NULL,
  after_json    JSON NULL,
  created_at    DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_audit_actor (actor_user_id),
  KEY ix_audit_entity (entity_table, entity_id),
  CONSTRAINT fk_audit_actor FOREIGN KEY (actor_user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE documents (
  id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  owner_user_id   BIGINT UNSIGNED NOT NULL,
  doc_type        VARCHAR(100) NOT NULL,
  file_url        VARCHAR(500) NOT NULL,
  issued_on       DATE NULL,
  expires_on      DATE NULL,
  verified_status VARCHAR(50) NULL,
  PRIMARY KEY (id),
  KEY ix_docs_owner (owner_user_id),
  KEY ix_docs_exp (expires_on),
  CONSTRAINT fk_docs_owner FOREIGN KEY (owner_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
