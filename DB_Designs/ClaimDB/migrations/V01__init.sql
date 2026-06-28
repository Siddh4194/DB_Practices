-- Employee Reimbursement / Claims Management Schema
-- Corrected CREATE TABLE version
-- Unique constraints and enums are intentionally not added yet.

CREATE TABLE users (
  id              uuid PRIMARY KEY,
  email           varchar(255) UNIQUE NOT NULL,
  password_hash   varchar(255) NOT NULL,
  created_at      timestamptz DEFAULT now(),
  updated_at      timestamptz DEFAULT now()
);

CREATE TABLE departments (
  id          uuid PRIMARY KEY,
  name        varchar(150) NOT NULL,
  created_at  timestamptz DEFAULT now(),
  updated_at  timestamptz DEFAULT now()
);

CREATE TYPE employee_role AS ENUM ('hr','manager','associate-manager','developer','staff');

CREATE TABLE employees (
  emp_id         varchar(50) UNIQUE PRIMARY KEY,
  name           varchar(150) NOT NULL,
  role           employee_role NOT NULL DEFAULT 'staff',
  phone_number   varchar(20) NOT NULL,
  department_id  uuid NOT NULL,
  user_id        uuid NOT NULL,
  created_by     uuid,
  updated_by     uuid,
  deleted_at     timestamptz,
  created_at     timestamptz DEFAULT now(),
  updated_at     timestamptz DEFAULT now(),

  CONSTRAINT fk_employees_department
    FOREIGN KEY (department_id)
    REFERENCES departments(id),

  CONSTRAINT fk_employees_user
    FOREIGN KEY (user_id)
    REFERENCES users(id),

  CONSTRAINT fk_employees_created_by
    FOREIGN KEY (created_by)
    REFERENCES users(id),

  CONSTRAINT fk_employees_updated_by
    FOREIGN KEY (updated_by)
    REFERENCES users(id)
);

COMMENT ON TABLE employees IS 'Contains employee profile data linked with user account.';

CREATE TABLE claim_types (
  id          uuid PRIMARY KEY,
  name        varchar(100) UNIQUE NOT NULL,
  active      boolean DEFAULT true,
  created_at  timestamptz DEFAULT now(),
  updated_at  timestamptz DEFAULT now()
);

CREATE TABLE department_budget_policies (
  id             uuid PRIMARY KEY,
  department_id  uuid NOT NULL,
  claim_type_id  uuid NOT NULL,
  monthly_limit  numeric(12,2) CHECK (monthly_limit > 0),
  yearly_limit   numeric(12,2) CHECK (yearly_limit > 0),
  created_at     timestamptz DEFAULT now(),
  updated_at     timestamptz DEFAULT now(),

  CONSTRAINT fk_department_budget_policies_department
    FOREIGN KEY (department_id)
    REFERENCES departments(id),

  CONSTRAINT fk_department_budget_policies_claim_type
    FOREIGN KEY (claim_type_id)
    REFERENCES claim_types(id)
);

CREATE TABLE employee_budgets (
  id                uuid PRIMARY KEY,
  emp_id            varchar(50) NOT NULL,
  claim_type_id     uuid NOT NULL,
  budget_month      int NOT NULL CHECK (budget_month BETWEEN 1 AND 12),
  budget_year       int NOT NULL CHECK (budget_year >= 2000),
  held_amount       numeric(12,2) DEFAULT 0  CHECK (held_amount >= 0),
  total_limit       numeric(12,2) NOT NULL CHECK (total_limit >= 0),
  used_amount       numeric(12,2) DEFAULT 0,
  available_amount  numeric(12,2) NOT NULL CHECK (available_amount >= 0),
  created_at        timestamptz DEFAULT now(),
  updated_at        timestamptz DEFAULT now(),

  CONSTRAINT fk_employee_budgets_employee
    FOREIGN KEY (emp_id)
    REFERENCES employees(emp_id),

  CONSTRAINT fk_employee_budgets_claim_type
    FOREIGN KEY (claim_type_id)
    REFERENCES claim_types(id)
);

COMMENT ON TABLE employee_budgets IS 'Monthly expense tracking for employee by claim type.';

CREATE TYPE claim_life_cycle_type AS ENUM('employee_init','reporting_manager','finance_approve','payment_team');
CREATE TYPE claim_status_type AS ENUM('initiated','in_process','approved','closed');

CREATE TABLE claims (
  claim_id          uuid PRIMARY KEY,
  emp_id            varchar(50) NOT NULL,
  claim_type_id     uuid NOT NULL,
  amount            numeric(12,2) NOT NULL CHECK (amount > 0),
  description       text,
  claim_status      claim_status_type NOT NULL DEFAULT 'initiated',
  next_approval     claim_life_cycle_type NOT NULL DEFAULT 'employee_init',
  submitted_at      timestamptz,
  approved_at       timestamptz,
  rejected_at       timestamptz,
  rejection_reason  text,
  created_at        timestamptz DEFAULT now(),
  updated_at        timestamptz DEFAULT now(),

  CONSTRAINT fk_claims_employee
    FOREIGN KEY (emp_id)
    REFERENCES employees(emp_id),

  CONSTRAINT fk_claims_claim_type
    FOREIGN KEY (claim_type_id)
    REFERENCES claim_types(id)
);

CREATE TYPE attachment_type AS ENUM('pdf','img','url');

CREATE TABLE claim_attachments (
  id              uuid PRIMARY KEY,
  claim_id        uuid NOT NULL,
  attachment_url  text NOT NULL,
  attachment_type attachment_type NOT NULL,
  created_at      timestamptz DEFAULT now(),

  CONSTRAINT fk_claim_attachments_claim
    FOREIGN KEY (claim_id)
    REFERENCES claims(claim_id)
);

CREATE TYPE approval_status_type AS ENUM ('approved','rejected');

CREATE TABLE claim_approvals (
  id               uuid PRIMARY KEY,
  claim_id         uuid NOT NULL,
  approver_id      varchar(50) NOT NULL,
  approval_stage   claim_life_cycle_type NOT NULL,
  approval_status  approval_status_type NOT NULL,
  reason           text,
  created_at       timestamptz DEFAULT now(),

  CONSTRAINT fk_claim_approvals_claim
    FOREIGN KEY (claim_id)
    REFERENCES claims(claim_id),

  CONSTRAINT fk_claim_approvals_approver
    FOREIGN KEY (approver_id)
    REFERENCES employees(emp_id)
);

COMMENT ON TABLE claim_approvals IS 'Approval history of claim for every approval stage.';

CREATE TABLE claim_status_history (
  id           uuid PRIMARY KEY,
  claim_id     uuid NOT NULL,
  changed_by   varchar(50) NOT NULL,
  from_status  claim_status_type NOT NULL,
  to_status    claim_status_type NOT NULL,
  reason       text,
  created_at   timestamptz DEFAULT now(),

  CONSTRAINT fk_claim_status_history_claim
    FOREIGN KEY (claim_id)
    REFERENCES claims(claim_id),

  CONSTRAINT fk_claim_status_history_changed_by
    FOREIGN KEY (changed_by)
    REFERENCES employees(emp_id)
);

CREATE TYPE budget_transaction_type AS ENUM ('hold','release','consume');

CREATE TABLE budget_transactions (
  id                  uuid PRIMARY KEY,
  employee_budget_id  uuid NOT NULL,
  claim_id            uuid NOT NULL,
  amount              numeric(12,2) NOT NULL CHECK (amount > 0),
  transaction_type    budget_transaction_type NOT NULL,
  balance_before      numeric(12,2) NOT NULL CHECK (balance_before >= 0),
  balance_after       numeric(12,2) NOT NULL CHECK (balance_after >= 0),
  created_at          timestamptz DEFAULT now(),

  CONSTRAINT fk_budget_transactions_employee_budget
    FOREIGN KEY (employee_budget_id)
    REFERENCES employee_budgets(id),

  CONSTRAINT fk_budget_transactions_claim
    FOREIGN KEY (claim_id)
    REFERENCES claims(claim_id)
);

CREATE TABLE payments (
  payment_id            uuid PRIMARY KEY,
  claim_id              uuid NOT NULL,
  amount                numeric(12,2) NOT NULL CHECK (amount > 0),
  created_by            varchar(50) NOT NULL,
  payment_performed_by  varchar(50) NOT NULL,
  payment_reference     varchar(150),
  created_at            timestamptz DEFAULT now(),
  updated_at            timestamptz DEFAULT now(),

  CONSTRAINT fk_payments_claim
    FOREIGN KEY (claim_id)
    REFERENCES claims(claim_id),

  CONSTRAINT fk_payments_created_by
    FOREIGN KEY (created_by)
    REFERENCES employees(emp_id),

  CONSTRAINT fk_payments_performed_by
    FOREIGN KEY (payment_performed_by)
    REFERENCES employees(emp_id)
);

CREATE TABLE audit_logs (
  id           uuid PRIMARY KEY,
  actor_id     varchar(50) NOT NULL,
  action       varchar(100) NOT NULL,
  entity_type  varchar(100) NOT NULL,
  entity_id    varchar(100) NOT NULL,
  old_value    text,
  new_value    text,
  created_at   timestamptz DEFAULT now(),

  CONSTRAINT fk_audit_logs_actor
    FOREIGN KEY (actor_id)
    REFERENCES employees(emp_id)
);

-- Optional company-level monthly budget table.
-- Keep only if the system needs overall company budget tracking.
CREATE TABLE company_monthly_budgets (
  id            uuid PRIMARY KEY,
  budget_for_month  int NOT NULL CHECK (budget_for_month > 0),
  budget_year   int NOT NULL CHECK (budget_year >= budget_for_month),
  total_budget  numeric(12,2) NOT NULL,
  created_at    timestamptz DEFAULT now(),
  updated_at    timestamptz DEFAULT now()
);
