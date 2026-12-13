-- BookMe Production PostgreSQL Database Schema (Free Tier Compatible)

-- 1. Users Table
CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(64) PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    name VARCHAR(255) NOT NULL,
    phone VARCHAR(50),
    university VARCHAR(255),
    cnic_number VARCHAR(50),
    avatar_url TEXT,
    student_status VARCHAR(20) DEFAULT 'none',
    is_host BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 2. Stays Table
CREATE TABLE IF NOT EXISTS stays (
    id VARCHAR(64) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL,
    area VARCHAR(100) NOT NULL,
    city VARCHAR(100) DEFAULT 'Islamabad',
    address TEXT NOT NULL,
    rating NUMERIC(3,2) DEFAULT 4.5,
    review_count INT DEFAULT 0,
    safety_score INT DEFAULT 95,
    food_rating NUMERIC(3,2) DEFAULT 4.5,
    starting_price_per_night NUMERIC(10,2) NOT NULL,
    photos TEXT[] DEFAULT '{}',
    description TEXT,
    amenities TEXT[] DEFAULT '{}',
    house_rules TEXT[] DEFAULT '{}',
    cancellation_policy VARCHAR(100) DEFAULT 'Flexible',
    is_student_pick BOOLEAN DEFAULT FALSE,
    is_popular BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 3. Rooms Table
CREATE TABLE IF NOT EXISTS rooms (
    id VARCHAR(64) PRIMARY KEY,
    stay_id VARCHAR(64) REFERENCES stays(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    price_per_night NUMERIC(10,2) NOT NULL,
    beds_available INT DEFAULT 1,
    capacity_info VARCHAR(255),
    features TEXT[] DEFAULT '{}'
);

-- 4. Bookings Table
CREATE TABLE IF NOT EXISTS bookings (
    id VARCHAR(64) PRIMARY KEY,
    booking_code VARCHAR(50) UNIQUE NOT NULL,
    stay_id VARCHAR(64) REFERENCES stays(id) ON DELETE SET NULL,
    room_id VARCHAR(64) REFERENCES rooms(id) ON DELETE SET NULL,
    user_id VARCHAR(64) REFERENCES users(id) ON DELETE CASCADE,
    check_in DATE NOT NULL,
    check_out DATE NOT NULL,
    nights INT NOT NULL,
    guest_count INT DEFAULT 1,
    guest_name VARCHAR(255) NOT NULL,
    cnic_number VARCHAR(50) NOT NULL,
    guest_phone VARCHAR(50) NOT NULL,
    room_subtotal NUMERIC(10,2) NOT NULL,
    service_fee NUMERIC(10,2) DEFAULT 500.00,
    student_discount NUMERIC(10,2) DEFAULT 0.00,
    promo_discount NUMERIC(10,2) DEFAULT 0.00,
    total_amount NUMERIC(10,2) NOT NULL,
    payment_method VARCHAR(100) NOT NULL,
    status VARCHAR(50) DEFAULT 'confirmed',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 5. Reviews Table
CREATE TABLE IF NOT EXISTS reviews (
    id VARCHAR(64) PRIMARY KEY,
    stay_id VARCHAR(64) REFERENCES stays(id) ON DELETE CASCADE,
    user_name VARCHAR(255) NOT NULL,
    user_avatar TEXT,
    rating NUMERIC(3,2) NOT NULL,
    comment TEXT,
    cleanliness_rating NUMERIC(3,2) DEFAULT 5.0,
    food_rating NUMERIC(3,2) DEFAULT 4.5,
    staff_rating NUMERIC(3,2) DEFAULT 4.8,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 6. Student Verifications Table
CREATE TABLE IF NOT EXISTS student_verifications (
    id VARCHAR(64) PRIMARY KEY,
    user_id VARCHAR(64) REFERENCES users(id) ON DELETE CASCADE,
    university VARCHAR(255) NOT NULL,
    id_number VARCHAR(100) NOT NULL,
    id_card_url TEXT,
    status VARCHAR(50) DEFAULT 'pending',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Seed Reference Stays
INSERT INTO stays (id, name, type, area, city, address, rating, review_count, safety_score, food_rating, starting_price_per_night, photos, description, amenities, house_rules, cancellation_policy, is_student_pick, is_popular)
VALUES
('s1', 'Scholar''s Haven Boys Hostel', 'Hostel', 'H-12', 'Islamabad', 'Street 4, Sector H-12, Opposite NUST Gate 1', 4.8, 124, 96, 4.5, 2500, ARRAY['https://images.unsplash.com/photo-1555854877-bab0e564b8d5?w=800'], 'Modern student hostel across NUST Gate 1', ARRAY['High Speed Wi-Fi', '3 Daily Meals', 'Generator Backup'], ARRAY['Quiet hours 10 PM'], 'Flexible', TRUE, TRUE)
ON CONFLICT (id) DO NOTHING;
