-- ==============================================================================
-- PRODUCTION B2B MARKETPLACE DATABASE SCHEMA (POSTGRESQL)
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ==========================================
-- GENERIC AUDIT TRIGGER FUNCTION
-- ==========================================
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
   NEW.updated_at = CURRENT_TIMESTAMP;
   RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ==========================================
-- 1. AUTH & USERS (PHASE 1 & 4)
-- ==========================================
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    firebase_uid VARCHAR(128) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(20) UNIQUE,
    full_name VARCHAR(255) NOT NULL,
    designation VARCHAR(150),
    department VARCHAR(150),
    profile_image TEXT,
    state VARCHAR(100),
    city VARCHAR(100),
    interests TEXT[],
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- ==========================================
-- 2. LOCATIONS (PHASE 2)
-- ==========================================
CREATE TABLE locations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    country VARCHAR(100) NOT NULL,
    state VARCHAR(100) NOT NULL,
    district VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL,
    pincode VARCHAR(20),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX idx_locations_city ON locations(city varchar_pattern_ops);
CREATE INDEX idx_locations_state ON locations(state varchar_pattern_ops);

-- ==========================================
-- 3. COMPANIES & TEAM MANAGEMENT (PHASE 5 & 16)
-- ==========================================
CREATE TABLE companies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_name VARCHAR(255) NOT NULL,
    gst_number VARCHAR(15) UNIQUE,
    pan_number VARCHAR(10) UNIQUE,
    msme_number VARCHAR(50),
    cin_number VARCHAR(50),
    iec_number VARCHAR(50),
    website VARCHAR(255),
    email VARCHAR(255) UNIQUE,
    phone VARCHAR(20),
    description TEXT,
    address TEXT,
    state VARCHAR(100),
    city VARCHAR(100),
    pincode VARCHAR(20),
    logo_url TEXT,
    verification_status VARCHAR(50) DEFAULT 'unverified',
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_companies_updated_at BEFORE UPDATE ON companies FOR EACH ROW EXECUTE FUNCTION update_timestamp();
CREATE INDEX idx_companies_name ON companies(company_name varchar_pattern_ops);

CREATE TABLE team_roles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    role_name VARCHAR(100) UNIQUE NOT NULL,
    description TEXT
);

CREATE TABLE team_permissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    role_id UUID REFERENCES team_roles(id) ON DELETE CASCADE,
    resource VARCHAR(100) NOT NULL,
    can_create BOOLEAN DEFAULT false,
    can_read BOOLEAN DEFAULT true,
    can_update BOOLEAN DEFAULT false,
    can_delete BOOLEAN DEFAULT false,
    UNIQUE(role_id, resource)
);

CREATE TABLE company_members (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    role_id UUID REFERENCES team_roles(id),
    joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    is_active BOOLEAN DEFAULT true,
    UNIQUE(company_id, user_id)
);
CREATE INDEX idx_company_members_user ON company_members(user_id);

CREATE TABLE company_join_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    status VARCHAR(50) DEFAULT 'pending', -- pending, approved, rejected
    requested_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    resolved_at TIMESTAMP,
    resolved_by UUID REFERENCES users(id)
);

-- ==========================================
-- 4. PRODUCTS, SERVICES, MACHINERY & INVENTORY (PHASE 7, 8, 9, 23)
-- ==========================================
CREATE TABLE product_categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(150) UNIQUE NOT NULL,
    parent_id UUID REFERENCES product_categories(id)
);

CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    category_id UUID REFERENCES product_categories(id),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    base_price DECIMAL(12, 2),
    min_negotiation_price DECIMAL(12, 2), -- Phase 11
    max_discount_percent DECIMAL(5, 2),   -- Phase 11
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION update_timestamp();
CREATE INDEX idx_products_company ON products(company_id);

CREATE TABLE inventory (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    product_id UUID REFERENCES products(id) ON DELETE CASCADE UNIQUE,
    available_qty INTEGER DEFAULT 0,
    reserved_qty INTEGER DEFAULT 0,
    low_stock_threshold INTEGER DEFAULT 10,
    visibility VARCHAR(50) DEFAULT 'both', -- 'inventory_only', 'products_only', 'both'
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_inventory_updated_at BEFORE UPDATE ON inventory FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE inventory_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    inventory_id UUID REFERENCES inventory(id) ON DELETE CASCADE,
    transaction_type VARCHAR(50), -- in, out, reserved, adjusted
    qty_change INTEGER NOT NULL,
    reference_type VARCHAR(100), -- order, manual, return
    reference_id UUID,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Product->Inventory Trigger
CREATE OR REPLACE FUNCTION trg_create_product_inventory()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO inventory (company_id, product_id, available_qty)
    VALUES (NEW.company_id, NEW.id, 0);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER after_product_insert
AFTER INSERT ON products
FOR EACH ROW EXECUTE FUNCTION trg_create_product_inventory();

CREATE TABLE service_categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(150) UNIQUE NOT NULL
);

CREATE TABLE services (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    category_id UUID REFERENCES service_categories(id),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    base_price DECIMAL(12, 2),
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_services_updated_at BEFORE UPDATE ON services FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE machinery_categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(150) UNIQUE NOT NULL
);

CREATE TABLE machineries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    category_id UUID REFERENCES machinery_categories(id),
    machine_name VARCHAR(255) NOT NULL,
    specifications TEXT,
    price DECIMAL(12, 2),
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_machineries_updated_at BEFORE UPDATE ON machineries FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- ==========================================
-- 5. RFQs & NEGOTIATION (PHASE 10 & 11)
-- ==========================================
CREATE TABLE rfqs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    buyer_company_id UUID REFERENCES companies(id) NOT NULL,
    rfq_type VARCHAR(50) NOT NULL, -- product, service, machinery
    title VARCHAR(255) NOT NULL,
    description TEXT,
    status VARCHAR(50) DEFAULT 'open', -- open, closed, awarded, cancelled
    deadline TIMESTAMP,
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_rfqs_updated_at BEFORE UPDATE ON rfqs FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE rfq_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    rfq_id UUID REFERENCES rfqs(id) ON DELETE CASCADE,
    item_reference_id UUID, -- Optionally links to product/service/machinery if known
    name VARCHAR(255) NOT NULL,
    quantity INTEGER,
    uom VARCHAR(50),
    target_price DECIMAL(12, 2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE rfq_status_history (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    rfq_id UUID REFERENCES rfqs(id) ON DELETE CASCADE,
    changed_by UUID REFERENCES users(id),
    old_status VARCHAR(50),
    new_status VARCHAR(50),
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE negotiations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    rfq_id UUID REFERENCES rfqs(id),
    buyer_company_id UUID REFERENCES companies(id),
    seller_company_id UUID REFERENCES companies(id),
    status VARCHAR(50) DEFAULT 'in_progress', -- in_progress, accepted, rejected
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_negotiations_updated_at BEFORE UPDATE ON negotiations FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE negotiation_messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    negotiation_id UUID REFERENCES negotiations(id) ON DELETE CASCADE,
    sender_company_id UUID REFERENCES companies(id),
    offered_price DECIMAL(12, 2),
    message TEXT,
    is_auto_ai BOOLEAN DEFAULT false,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- 6. DEAL ROOMS, CHAT & QUOTATIONS (PHASE 12, 13, 14)
-- ==========================================
CREATE TABLE deal_rooms (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_a_id UUID REFERENCES companies(id) NOT NULL,
    company_b_id UUID REFERENCES companies(id) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    -- Rule: One company pair = one deal room
    CONSTRAINT unique_company_pair UNIQUE (
        LEAST(company_a_id, company_b_id),
        GREATEST(company_a_id, company_b_id)
    )
);

CREATE TABLE deal_room_members (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    deal_room_id UUID REFERENCES deal_rooms(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    company_id UUID REFERENCES companies(id),
    joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(deal_room_id, user_id)
);

CREATE TABLE rfq_threads (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    deal_room_id UUID REFERENCES deal_rooms(id) ON DELETE CASCADE,
    rfq_id UUID REFERENCES rfqs(id) ON DELETE CASCADE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(deal_room_id, rfq_id)
);

-- Note: Realtime Chat is mainly in Firebase Firestore (Phase 13), 
-- but PostgreSQL stores metadata for archival or references if needed.
CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    deal_room_id UUID REFERENCES deal_rooms(id) ON DELETE CASCADE,
    sender_user_id UUID REFERENCES users(id),
    rfq_thread_id UUID REFERENCES rfq_threads(id), -- For threading inside a deal room
    message_type VARCHAR(50) DEFAULT 'text', -- text, file, quotation, system
    content TEXT,
    firebase_message_id VARCHAR(255), -- Reference to actual RT document
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE message_attachments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    message_id UUID REFERENCES messages(id) ON DELETE CASCADE,
    file_url TEXT NOT NULL,
    file_type VARCHAR(100),
    file_size BIGINT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE quotations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    rfq_id UUID REFERENCES rfqs(id) NOT NULL,
    seller_company_id UUID REFERENCES companies(id) NOT NULL,
    deal_room_id UUID REFERENCES deal_rooms(id),
    version_number INTEGER DEFAULT 1,
    status VARCHAR(50) DEFAULT 'draft', -- draft, submitted, accepted, rejected
    valid_until TIMESTAMP,
    total_amount DECIMAL(15, 2),
    tax_amount DECIMAL(15, 2),
    net_amount DECIMAL(15, 2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    -- Rule: Quotation Generated Once (Per RFQ + Seller pair, handling versions if needed, but uniqueness constraint enforces it)
    UNIQUE(rfq_id, seller_company_id, version_number)
);
CREATE TRIGGER trg_quotations_updated_at BEFORE UPDATE ON quotations FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE quotation_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    quotation_id UUID REFERENCES quotations(id) ON DELETE CASCADE,
    rfq_item_id UUID REFERENCES rfq_items(id),
    description TEXT,
    quantity INTEGER,
    unit_price DECIMAL(12, 2),
    discount_percent DECIMAL(5, 2) DEFAULT 0,
    tax_percent DECIMAL(5, 2) DEFAULT 0,
    line_total DECIMAL(15, 2)
);

CREATE TABLE quotation_versions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    quotation_id UUID REFERENCES quotations(id) ON DELETE CASCADE,
    previous_version_data JSONB,
    superseded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Deal Room Uniqueness Trigger / Function
CREATE OR REPLACE FUNCTION get_or_create_deal_room(comp_a UUID, comp_b UUID)
RETURNS UUID AS $$
DECLARE
    room_id UUID;
    least_comp UUID := LEAST(comp_a, comp_b);
    greatest_comp UUID := GREATEST(comp_a, comp_b);
BEGIN
    SELECT id INTO room_id 
    FROM deal_rooms 
    WHERE company_a_id = least_comp AND company_b_id = greatest_comp;
    
    IF room_id IS NULL THEN
        INSERT INTO deal_rooms(company_a_id, company_b_id)
        VALUES(least_comp, greatest_comp)
        RETURNING id INTO room_id;
    END IF;
    
    RETURN room_id;
END;
$$ LANGUAGE plpgsql;

-- ==========================================
-- 7. ORDERS, INVOICES & PAYMENTS
-- ==========================================
CREATE TABLE orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    quotation_id UUID REFERENCES quotations(id),
    buyer_company_id UUID REFERENCES companies(id),
    seller_company_id UUID REFERENCES companies(id),
    order_number VARCHAR(100) UNIQUE,
    total_amount DECIMAL(15, 2),
    status VARCHAR(50) DEFAULT 'processing', -- processing, shipped, delivered, cancelled
    placed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE order_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID REFERENCES orders(id) ON DELETE CASCADE,
    product_id UUID REFERENCES products(id),
    quantity INTEGER NOT NULL,
    unit_price DECIMAL(12, 2) NOT NULL,
    line_total DECIMAL(15, 2) NOT NULL
);

CREATE TABLE invoices (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id UUID REFERENCES orders(id) ON DELETE CASCADE,
    invoice_number VARCHAR(100) UNIQUE,
    subtotal DECIMAL(15, 2),
    tax_amount DECIMAL(15, 2),
    total_amount DECIMAL(15, 2),
    status VARCHAR(50) DEFAULT 'unpaid', -- unpaid, partial, paid
    due_date TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_invoices_updated_at BEFORE UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE invoice_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    invoice_id UUID REFERENCES invoices(id) ON DELETE CASCADE,
    description TEXT,
    quantity INTEGER,
    unit_price DECIMAL(12, 2),
    line_total DECIMAL(15, 2)
);

CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    invoice_id UUID REFERENCES invoices(id),
    amount DECIMAL(15, 2) NOT NULL,
    payment_method VARCHAR(100),
    transaction_reference VARCHAR(255),
    status VARCHAR(50) DEFAULT 'completed',
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- 8. LEADS & ASSIGNMENTS (PHASE 15)
-- ==========================================
CREATE TABLE leads (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lead_type VARCHAR(50), -- buyer, seller, rfq, question, job
    reference_id UUID, -- ID to the source (RFQ, Question, etc)
    company_id UUID REFERENCES companies(id), -- The company this lead belongs to
    source VARCHAR(255),
    status VARCHAR(50) DEFAULT 'new', -- new, contacted, qualified, lost, converted
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_leads_updated_at BEFORE UPDATE ON leads FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- Table to track round-robin state for lead assignment
CREATE TABLE round_robin_trackers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) UNIQUE,
    last_assigned_user_id UUID REFERENCES users(id),
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE lead_assignments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    lead_id UUID REFERENCES leads(id) ON DELETE CASCADE,
    assigned_to UUID REFERENCES users(id),
    assigned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- 9. JOBS & EVENTS (PHASE 17 & 18)
-- ==========================================
CREATE TABLE jobs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    requirements TEXT,
    location VARCHAR(255),
    job_type VARCHAR(50), -- full-time, part-time, contract
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_jobs_updated_at BEFORE UPDATE ON jobs FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE job_applications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    job_id UUID REFERENCES jobs(id) ON DELETE CASCADE,
    applicant_user_id UUID REFERENCES users(id),
    resume_url TEXT,
    cover_letter TEXT,
    status VARCHAR(50) DEFAULT 'applied', -- applied, under_review, interviewed, rejected, hired
    applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    start_time TIMESTAMP NOT NULL,
    end_time TIMESTAMP NOT NULL,
    location VARCHAR(255),
    is_virtual BOOLEAN DEFAULT false,
    virtual_link TEXT,
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_events_updated_at BEFORE UPDATE ON events FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE event_bookings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    event_id UUID REFERENCES events(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id),
    booking_status VARCHAR(50) DEFAULT 'confirmed',
    ticket_reference VARCHAR(100),
    booked_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- 10. NEWS, Q&A, SOCIAL (PHASE 19, 20, 21)
-- ==========================================
CREATE TABLE news (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    author_id UUID REFERENCES users(id),
    title VARCHAR(255) NOT NULL,
    content TEXT NOT NULL,
    media_url TEXT,
    is_published BOOLEAN DEFAULT false,
    published_at TIMESTAMP,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_news_updated_at BEFORE UPDATE ON news FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE comments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    entity_type VARCHAR(50), -- news, question, answer
    entity_id UUID NOT NULL, 
    author_id UUID REFERENCES users(id),
    content TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE mentions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    source_type VARCHAR(50), -- news, comment, message
    source_id UUID NOT NULL,
    mentioned_user_id UUID REFERENCES users(id),
    mentioned_company_id UUID REFERENCES companies(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE questions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    author_id UUID REFERENCES users(id),
    title VARCHAR(255) NOT NULL,
    body TEXT,
    is_resolved BOOLEAN DEFAULT false,
    deleted_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_questions_updated_at BEFORE UPDATE ON questions FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TABLE answers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    question_id UUID REFERENCES questions(id) ON DELETE CASCADE,
    author_id UUID REFERENCES users(id),
    company_id UUID REFERENCES companies(id), -- If answering on behalf of company
    body TEXT NOT NULL,
    is_accepted BOOLEAN DEFAULT false,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TRIGGER trg_answers_updated_at BEFORE UPDATE ON answers FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- ==========================================
-- 11. NOTIFICATIONS & ACTIVITY LOGS (PHASE 22 & 24)
-- ==========================================
-- While FCM handles pushing, we maintain a persistent queue/record here.
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id),
    title VARCHAR(255) NOT NULL,
    body TEXT,
    type VARCHAR(50), -- rfq, msg, order, system
    reference_id UUID,
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE activity_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id),
    company_id UUID REFERENCES companies(id),
    action VARCHAR(100) NOT NULL,
    entity_type VARCHAR(50),
    entity_id UUID,
    metadata JSONB,
    ip_address VARCHAR(45),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- ANALYTICS VIEWS (PHASE 24)
-- ==========================================
CREATE OR REPLACE VIEW v_company_analytics AS
SELECT 
    c.id AS company_id,
    c.company_name,
    COUNT(DISTINCT r.id) AS total_rfqs,
    COUNT(DISTINCT o.id) AS total_orders,
    SUM(o.total_amount) AS total_revenue,
    COUNT(DISTINCT l.id) AS total_leads
FROM companies c
LEFT JOIN rfqs r ON c.id = r.buyer_company_id
LEFT JOIN orders o ON c.id = o.seller_company_id AND o.status = 'delivered'
LEFT JOIN leads l ON c.id = l.company_id
GROUP BY c.id, c.company_name;

-- ==============================================================================
-- END OF SCHEMA
-- ==============================================================================
