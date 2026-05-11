-- 1. ADMiN TABLE
CREATE TABLE tbl_admin (
    admin_id SERIAL PRIMARY KEY,
    admin_email TEXT NOT NULL,
    admin_password TEXT NOT NULL
);

-- 2. LOCATION DATA TABLES
CREATE TABLE tbl_district (
    district_id SERIAL PRIMARY KEY,
    district_name TEXT NOT NULL
);

CREATE TABLE tbl_place (
    place_id SERIAL PRIMARY KEY,
    place_name TEXT NOT NULL,
    district_id BIGINT REFERENCES tbl_district(district_id) ON DELETE CASCADE
);

-- 3. USER TABLES (Linked to Supabase auth.users)
CREATE TABLE tbl_parent (
    -- UUID linking to Supabase's native auth table
    parent_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    parent_name TEXT NOT NULL,
    parent_email TEXT NOT NULL UNIQUE,
    parent_contact TEXT NOT NULL,
    parent_address TEXT,
    parent_photo TEXT,
    place_id BIGINT REFERENCES tbl_place(place_id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE tbl_psychologist (
    psychologist_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    psychologist_name TEXT NOT NULL,
    psychologist_email TEXT NOT NULL UNIQUE,
    psychologist_contact TEXT NOT NULL,
    psychologist_qualification TEXT NOT NULL,
    psychologist_experience TEXT NOT NULL,
    psychologist_photo TEXT,     -- URL from storage
    psychologist_proof TEXT,     -- URL from storage
    psychologist_password TEXT,
    psychologist_status INT DEFAULT 0, -- 0: Pending, 1: Accepted, 2: Rejected
    place_id BIGINT REFERENCES tbl_place(place_id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 4. CHILDREN (MAPPED TO PARENTS)
CREATE TABLE tbl_child (
    child_id SERIAL PRIMARY KEY,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    child_name TEXT NOT NULL,
    child_age TEXT,
    child_gender TEXT,
    child_relation TEXT,
    child_photo TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 5. AVAILABILITY & APPOINTMENTS
CREATE TABLE tbl_availability (
    availability_id SERIAL PRIMARY KEY,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    availability_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    availability_status INT DEFAULT 0, -- 0: Available, 1: Booked/Dropped
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE tbl_appointment (
    appointment_id SERIAL PRIMARY KEY,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    availability_id BIGINT REFERENCES tbl_availability(availability_id) ON DELETE CASCADE,
    child_id BIGINT REFERENCES tbl_child(child_id) ON DELETE SET NULL,
    appointment_date TIMESTAMP WITH TIME ZONE,
    appointment_type INT,              -- 0: Offline, 1: Online
    appointment_status INT DEFAULT 0,  -- 0: Pending, 1: Accepted, 2: Declined, 3: Cancelled
    payment_status INT DEFAULT 0,      -- 0: Unpaid, 1: Paid
    payment_id TEXT,                   -- 'TXN...' logic from payment success
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 6. COMMUNITY / SOCIAL FEATURES
CREATE TABLE tbl_post (
    post_id SERIAL PRIMARY KEY,
    post_title TEXT NOT NULL,
    post_details TEXT,
    post_file TEXT,
    comment_status INT DEFAULT 2,     -- 1: Psychologists only, 2: Everyone
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE tbl_like (
    like_id SERIAL PRIMARY KEY,
    post_id BIGINT REFERENCES tbl_post(post_id) ON DELETE CASCADE,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE tbl_comment (
    comment_id SERIAL PRIMARY KEY,
    post_id BIGINT REFERENCES tbl_post(post_id) ON DELETE CASCADE,
    parent_comment_id BIGINT REFERENCES tbl_comment(comment_id) ON DELETE CASCADE, -- For nested threading
    comment_content TEXT NOT NULL,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 7. NOTIFICATIONS & COMMUNICATION
CREATE TABLE tbl_notification (
    notification_id SERIAL PRIMARY KEY,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    notification_title TEXT NOT NULL,
    notification_message TEXT NOT NULL,
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE tbl_chat (
    chat_id SERIAL PRIMARY KEY,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    chat_content TEXT NOT NULL,
    sender_type TEXT NOT NULL, -- e.g. 'Parent' or 'Psychologist' to distinguish bubble
    chat_time TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 8. COMPLAINTS & FEEDBACK
CREATE TABLE tbl_complaint (
    complaint_id SERIAL PRIMARY KEY,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    complaint_title TEXT NOT NULL,
    complaint_details TEXT NOT NULL,
    complaint_reply TEXT,
    complaint_status INT DEFAULT 0, -- 0: Unread/Open, 1: Replied/Resolved
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE tbl_feedback (
    feedback_id SERIAL PRIMARY KEY,
    parent_id UUID REFERENCES tbl_parent(parent_id) ON DELETE CASCADE,
    psychologist_id UUID REFERENCES tbl_psychologist(psychologist_id) ON DELETE CASCADE,
    feedback_content TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);
