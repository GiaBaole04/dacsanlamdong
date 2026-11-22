-- =========================================================
-- DATABASE: DACSANLAM DONG
-- Website thương mại điện tử đặc sản Lâm Đồng
-- Chạy toàn bộ file này 1 lần trong HeidiSQL / MariaDB
-- Có thể chạy lại nhiều lần
--
-- File này ĐÃ GỒM sẵn ràng buộc CHECK (giá, tồn kho, số lượng không âm...)
-- và các chỉ mục giúp trang thống kê nhanh hơn, nên KHÔNG cần chạy thêm file nào khác.
-- Yêu cầu: MariaDB 10.3 trở lên (XAMPP đời mới đều đạt).
-- Muốn có thêm dữ liệu demo cho biểu đồ thống kê: chạy riêng seed-demo-data.sql SAU file này.
-- =========================================================

CREATE DATABASE IF NOT EXISTS dacsanlamdong
CHARACTER SET utf8mb4
COLLATE utf8mb4_unicode_ci;

USE dacsanlamdong;

-- =========================================================
-- 0. TẮT KIỂM TRA KHÓA NGOẠI
-- =========================================================

SET FOREIGN_KEY_CHECKS = 0;

-- =========================================================
-- 1. XÓA CÁC BẢNG CŨ
-- =========================================================

DROP TABLE IF EXISTS order_events;
DROP TABLE IF EXISTS cart_items;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS product_variants;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS stories;
DROP TABLE IF EXISTS users;

-- =========================================================
-- 2. BẢNG USERS
-- Tài khoản: admin / staff / customer
-- =========================================================

CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,

    full_name VARCHAR(255) NOT NULL,

    email VARCHAR(255) NOT NULL UNIQUE,

    password VARCHAR(255) NOT NULL,

    role ENUM('admin', 'staff', 'customer')
        NOT NULL DEFAULT 'customer',

    email_verified BOOLEAN NOT NULL DEFAULT FALSE,

    otp_code VARCHAR(6) NULL,

    otp_expires_at DATETIME NULL,

    otp_attempts INT NOT NULL DEFAULT 0,

    failed_attempts INT NOT NULL DEFAULT 0,

    locked_until DATETIME NULL,

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    INDEX idx_users_role_created (role, created_at)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 3. BẢNG CATEGORIES
-- Danh mục sản phẩm
-- =========================================================

CREATE TABLE categories (
    id INT AUTO_INCREMENT PRIMARY KEY,

    name VARCHAR(100) NOT NULL UNIQUE
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 4. BẢNG STORIES
-- Bài viết giới thiệu nguồn gốc đặc sản
-- =========================================================

CREATE TABLE stories (
    id INT AUTO_INCREMENT PRIMARY KEY,

    slug VARCHAR(160) NOT NULL UNIQUE,

    title VARCHAR(255) NOT NULL,

    excerpt VARCHAR(400) NULL,

    content TEXT,

    region VARCHAR(150),

    cover_url VARCHAR(255) NULL,

    image_note VARCHAR(500),

    is_published TINYINT(1) NOT NULL DEFAULT 1,

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_stories_published_created (is_published, created_at)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 5. BẢNG PRODUCTS
-- Thông tin chung sản phẩm
-- is_active:
--   1 = đang bán
--   0 = ẩn / ngừng bán
-- =========================================================

CREATE TABLE products (
    id INT AUTO_INCREMENT PRIMARY KEY,

    category_id INT NOT NULL,

    name VARCHAR(255) NOT NULL,

    description TEXT,

    region VARCHAR(150),

    image_note VARCHAR(500),

    image_url VARCHAR(255),

    is_active TINYINT(1) NOT NULL DEFAULT 1,

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (category_id)
        REFERENCES categories(id)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 6. BẢNG PRODUCT_VARIANTS
-- Quy cách / khối lượng
-- Mỗi quy cách có giá và tồn kho riêng
-- =========================================================

CREATE TABLE product_variants (
    id INT AUTO_INCREMENT PRIMARY KEY,

    product_id INT NOT NULL,

    variant_name VARCHAR(100) NOT NULL,

    price DECIMAL(12,2) NOT NULL,

    stock INT NOT NULL DEFAULT 0,

    FOREIGN KEY (product_id)
        REFERENCES products(id)
        ON DELETE CASCADE,

    -- Database tự chặn giá âm / tồn kho âm, dù code có lỗi
    CONSTRAINT chk_variants_price_nonneg CHECK (price >= 0),
    CONSTRAINT chk_variants_stock_nonneg CHECK (stock >= 0)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 7. BẢNG ORDERS
-- Đơn hàng
-- =========================================================

CREATE TABLE orders (
    id INT AUTO_INCREMENT PRIMARY KEY,

    user_id INT NOT NULL,

    receiver_name VARCHAR(255) NOT NULL,

    phone VARCHAR(30) NOT NULL,

    shipping_address VARCHAR(500) NOT NULL,

    note TEXT NULL,

    payment_method ENUM('cod', 'bank')
        NOT NULL DEFAULT 'cod',

    payment_status ENUM('unpaid', 'paid')
        NOT NULL DEFAULT 'unpaid',

    shipping_fee DECIMAL(12,2)
        NOT NULL DEFAULT 0,

    total_amount DECIMAL(12,2)
        NOT NULL DEFAULT 0,

    status ENUM(
        'pending',
        'processing',
        'shipped',
        'delivered',
        'cancelled'
    ) NOT NULL DEFAULT 'pending',

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
        REFERENCES users(id),

    CONSTRAINT chk_orders_total_nonneg CHECK (total_amount >= 0),
    CONSTRAINT chk_orders_shipping_nonneg CHECK (shipping_fee >= 0),

    -- Chỉ mục cho trang thống kê và danh sách đơn
    INDEX idx_orders_created_at (created_at),
    INDEX idx_orders_status_created (status, created_at)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 8. BẢNG ORDER_ITEMS
-- Chi tiết đơn hàng
--
-- product_name / variant_name / image_url:
-- Lưu snapshot tại thời điểm mua.
-- Sau này sản phẩm đổi tên/ảnh thì đơn cũ vẫn giữ dữ liệu cũ.
-- =========================================================

CREATE TABLE order_items (
    id INT AUTO_INCREMENT PRIMARY KEY,

    order_id INT NOT NULL,

    variant_id INT NOT NULL,

    quantity INT NOT NULL DEFAULT 1,

    price_at_order DECIMAL(12,2) NOT NULL,

    product_name VARCHAR(255) NULL,

    variant_name VARCHAR(100) NULL,

    image_url VARCHAR(255) NULL,

    FOREIGN KEY (order_id)
        REFERENCES orders(id)
        ON DELETE CASCADE,

    FOREIGN KEY (variant_id)
        REFERENCES product_variants(id),

    CONSTRAINT chk_order_items_quantity_pos CHECK (quantity >= 1),
    CONSTRAINT chk_order_items_price_nonneg CHECK (price_at_order >= 0)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 9. BẢNG CART_ITEMS
-- Giỏ hàng của khách hàng đã đăng nhập
-- =========================================================

CREATE TABLE cart_items (
    id INT AUTO_INCREMENT PRIMARY KEY,

    user_id INT NOT NULL,

    variant_id INT NOT NULL,

    quantity INT NOT NULL DEFAULT 1,

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY unique_user_variant (user_id, variant_id),

    FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    FOREIGN KEY (variant_id)
        REFERENCES product_variants(id)
        ON DELETE CASCADE,

    CONSTRAINT chk_cart_quantity_range CHECK (quantity BETWEEN 1 AND 999)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 10. BẢNG ORDER_EVENTS
-- Nhật ký xử lý đơn hàng
--
-- Ghi lại:
-- ai thay đổi trạng thái,
-- trạng thái cũ,
-- trạng thái mới,
-- thời gian thay đổi.
-- =========================================================

CREATE TABLE order_events (
    id INT AUTO_INCREMENT PRIMARY KEY,

    order_id INT NOT NULL,

    user_id INT NULL,

    event VARCHAR(30) NOT NULL,

    from_value VARCHAR(30) NULL,

    to_value VARCHAR(30) NULL,

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (order_id)
        REFERENCES orders(id)
        ON DELETE CASCADE,

    FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE SET NULL
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COLLATE=utf8mb4_unicode_ci;


-- =========================================================
-- 11. TÀI KHOẢN MẪU
--
-- Mật khẩu đăng nhập của tất cả tài khoản:
-- 123456
--
-- Password trong database đã được mã hóa bcrypt.
-- =========================================================

INSERT INTO users
(
    full_name,
    email,
    password,
    role,
    email_verified
)
VALUES
(
    'Quản trị viên',
    'admin@dacsanlamdong.vn',
    '$2b$10$iQ9PZHgpaUSDjzicblJVIOkKGxLyT.iKlH0k/wAbxlVdj3RFObZzC',
    'admin',
    TRUE
),
(
    'Nhân viên bán hàng',
    'staff@dacsanlamdong.vn',
    '$2b$10$iQ9PZHgpaUSDjzicblJVIOkKGxLyT.iKlH0k/wAbxlVdj3RFObZzC',
    'staff',
    TRUE
),
(
    'Nguyễn Văn A',
    'khacha@gmail.com',
    '$2b$10$iQ9PZHgpaUSDjzicblJVIOkKGxLyT.iKlH0k/wAbxlVdj3RFObZzC',
    'customer',
    TRUE
),
(
    'Trần Thị B',
    'khachb@gmail.com',
    '$2b$10$iQ9PZHgpaUSDjzicblJVIOkKGxLyT.iKlH0k/wAbxlVdj3RFObZzC',
    'customer',
    TRUE
);


-- =========================================================
-- 12. DANH MỤC
-- =========================================================

INSERT INTO categories (name)
VALUES
('Cà phê'),
('Trà'),
('Trái cây tươi'),
('Mứt / Trái cây sấy'),
('Hạt'),
('Đặc sản khác');


-- =========================================================
-- 13. SẢN PHẨM
-- =========================================================

INSERT INTO products
(
    name,
    category_id,
    description,
    region,
    image_note,
    image_url,
    is_active
)
VALUES

(
    'Cà phê Arabica Cầu Đất',
    1,
    'Cà phê Arabica rang mộc, hương thơm dịu, vị chua thanh đặc trưng.',
    'Cầu Đất, Lâm Đồng',
    'Tham khảo giá thị trường 500g khoảng 123.000–229.000đ; giá web được làm tròn.',
    '/images/products/ca-phe-arabica-cau-dat.jpg',
    1
),

(
    'Cà phê Robusta Bảo Lộc',
    1,
    'Cà phê Robusta rang mộc, vị đậm đà, phù hợp pha phin và pha máy.',
    'Bảo Lộc, Lâm Đồng',
    'Tham khảo mặt bằng Robusta 500g khoảng 140.000–191.000đ.',
    '/images/products/ca-phe-robusta-bao-loc.jpg',
    1
),

(
    'Cà phê Robusta Gia Nghĩa',
    1,
    'Robusta vùng đất bazan, vị đậm, thơm nồng, hậu vị rõ.',
    'Gia Nghĩa, Lâm Đồng',
    'Giá demo theo mặt bằng Robusta; cần thay bằng giá nhập thực tế khi làm thật.',
    '/images/products/ca-phe-robusta-gia-nghia.jpg',
    1
),

(
    'Trà Atiso Đà Lạt',
    2,
    'Trà atiso túi lọc đặc sản Đà Lạt, hương nhẹ, tiện dùng hằng ngày.',
    'Đà Lạt, Lâm Đồng',
    'Tham khảo nhiều dòng 50 túi khoảng 80.000–120.000đ; 100 túi khoảng 110.000–150.000đ.',
    '/images/products/tra-atiso-da-lat.jpg',
    1
),

(
    'Trà Ô long Bảo Lộc',
    2,
    'Trà Ô long Bảo Lộc hương thơm nhẹ, vị chát dịu, hậu ngọt.',
    'Bảo Lộc, Lâm Đồng',
    'Một số sản phẩm 200g hiện quanh 60.000–122.000đ.',
    '/images/products/tra-o-long-bao-loc.jpg',
    1
),

(
    'Dâu tây Đà Lạt',
    3,
    'Dâu tây tươi tuyển chọn, đóng hộp và giao nhanh để giữ độ tươi.',
    'Đà Lạt, Lâm Đồng',
    'Giá B2B tham khảo 250g 95.000đ và 500g 109.000đ; web bán lẻ tính thêm đóng gói.',
    '/images/products/dau-tay-da-lat.jpg',
    1
),

(
    'Thanh long ruột đỏ Hàm Thuận Nam',
    3,
    'Thanh long ruột đỏ vị ngọt thanh, đặc sản vùng Hàm Thuận Nam.',
    'Hàm Thuận Nam, Lâm Đồng',
    'Giá demo; nên cập nhật theo mùa và giá nhập thực tế.',
    '/images/products/thanh-long-ham-thuan-nam.jpg',
    1
),

(
    'Bơ Booth',
    3,
    'Bơ Booth thịt dẻo, thơm, thích hợp ăn trực tiếp hoặc làm sinh tố.',
    'Lâm Đồng',
    'Nguồn tham khảo hiện niêm yết 60.000đ; giá biến động theo mùa.',
    '/images/products/bo-booth.jpg',
    1
),

(
    'Hồng sấy dẻo Đà Lạt',
    4,
    'Hồng sấy dẻo mềm, vị ngọt tự nhiên, đóng gói hút chân không.',
    'Đà Lạt, Lâm Đồng',
    'Nguồn tham khảo: 250g khoảng 105.000đ; 500g khoảng 155.000–230.000đ tùy loại.',
    '/images/products/hong-say-deo-da-lat.jpg',
    1
),

(
    'Khoai lang sấy dẻo Đà Lạt',
    4,
    'Khoai lang sấy dẻo mềm, vị ngọt tự nhiên, tiện dùng làm quà.',
    'Đà Lạt, Lâm Đồng',
    'Nguồn tham khảo: 250g 70.000đ và 300g 90.000đ.',
    '/images/products/khoai-lang-say-deo.jpg',
    1
),

(
    'Chuối Laba sấy dẻo',
    4,
    'Chuối Laba sấy dẻo, thơm ngọt, đặc sản từ giống chuối bản địa.',
    'Đà Lạt, Lâm Đồng',
    'Nguồn tham khảo: 250g khoảng 75.000đ.',
    '/images/products/chuoi-laba-say-deo.jpg',
    1
),

(
    'Dâu tằm sấy dẻo',
    4,
    'Dâu tằm sấy dẻo có vị chua ngọt, dùng ăn vặt hoặc làm quà.',
    'Đà Lạt, Lâm Đồng',
    'Nguồn tham khảo: 150g khoảng 80.000đ.',
    '/images/products/dau-tam-say-deo.jpg',
    1
),

(
    'Dâu tây sấy dẻo',
    4,
    'Dâu tây sấy dẻo giữ vị thơm ngọt, phù hợp làm quà đặc sản.',
    'Đà Lạt, Lâm Đồng',
    'Nguồn tham khảo: 150g khoảng 95.000đ.',
    '/images/products/dau-tay-say-deo.jpg',
    1
),

(
    'Mứt dâu tây Đà Lạt',
    4,
    'Mứt dâu làm từ dâu tây, đường và mạch nha, vị ngọt thơm đặc trưng.',
    'Đà Lạt, Lâm Đồng',
    'Nguồn tham khảo: 500g khoảng 80.000đ.',
    '/images/products/mut-dau-tay-da-lat.jpg',
    1
),

(
    'Hạt mắc ca Lâm Đồng',
    5,
    'Hạt mắc ca tuyển chọn, béo bùi, phù hợp ăn vặt và làm quà.',
    'Lâm Đồng',
    'Nguồn tham khảo chính hãng: size A 250g 120.000đ, 500g 230.000đ.',
    '/images/products/hat-macca-lam-dong.jpg',
    1
),

(
    'Hạt điều rang muối',
    5,
    'Hạt điều rang muối giòn bùi, đóng gói tiện lợi.',
    'Lâm Đồng',
    'Nguồn tham khảo: 200g 85.000đ; 500g là mức demo làm tròn.',
    '/images/products/hat-dieu-rang-muoi.jpg',
    1
),

(
    'Tiêu đen Đắk Song',
    5,
    'Tiêu đen nguyên hạt thơm cay, sản phẩm vùng Đắk Song.',
    'Đắk Song, Lâm Đồng',
    'Nguồn tham khảo: 500g khoảng 124.999–129.000đ; giá web làm tròn.',
    '/images/products/tieu-den-dak-song.jpg',
    1
),

(
    'Nước mắm Phan Thiết truyền thống',
    6,
    'Nước mắm truyền thống Phan Thiết, vị đậm đà, dùng trong bữa cơm gia đình.',
    'Phan Thiết, Lâm Đồng',
    'Giá demo từ mặt bằng các sản phẩm chai/lốc bán online; cần xác nhận thương hiệu khi nhập.',
    '/images/products/nuoc-mam-phan-thiet.jpg',
    1
);


-- =========================================================
-- 14. PRODUCT VARIANTS
-- =========================================================

-- Cà phê Arabica Cầu Đất

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 120000, 60
FROM products
WHERE name = 'Cà phê Arabica Cầu Đất';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 220000, 40
FROM products
WHERE name = 'Cà phê Arabica Cầu Đất';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 420000, 20
FROM products
WHERE name = 'Cà phê Arabica Cầu Đất';


-- Cà phê Robusta Bảo Lộc

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 80000, 60
FROM products
WHERE name = 'Cà phê Robusta Bảo Lộc';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 150000, 40
FROM products
WHERE name = 'Cà phê Robusta Bảo Lộc';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 285000, 20
FROM products
WHERE name = 'Cà phê Robusta Bảo Lộc';


-- Cà phê Robusta Gia Nghĩa

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 80000, 50
FROM products
WHERE name = 'Cà phê Robusta Gia Nghĩa';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 150000, 35
FROM products
WHERE name = 'Cà phê Robusta Gia Nghĩa';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 280000, 15
FROM products
WHERE name = 'Cà phê Robusta Gia Nghĩa';


-- Trà Atiso Đà Lạt

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '50 túi', 90000, 50
FROM products
WHERE name = 'Trà Atiso Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '100 túi', 145000, 30
FROM products
WHERE name = 'Trà Atiso Đà Lạt';


-- Trà Ô long Bảo Lộc

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '100g', 75000, 50
FROM products
WHERE name = 'Trà Ô long Bảo Lộc';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '200g', 130000, 30
FROM products
WHERE name = 'Trà Ô long Bảo Lộc';


-- Dâu tây Đà Lạt

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 95000, 40
FROM products
WHERE name = 'Dâu tây Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 180000, 25
FROM products
WHERE name = 'Dâu tây Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 340000, 12
FROM products
WHERE name = 'Dâu tây Đà Lạt';


-- Thanh long

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '0.5kg', 30000, 100
FROM products
WHERE name = 'Thanh long ruột đỏ Hàm Thuận Nam';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 55000, 60
FROM products
WHERE name = 'Thanh long ruột đỏ Hàm Thuận Nam';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '2kg', 100000, 30
FROM products
WHERE name = 'Thanh long ruột đỏ Hàm Thuận Nam';


-- Bơ Booth

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 60000, 60
FROM products
WHERE name = 'Bơ Booth';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '2kg', 110000, 35
FROM products
WHERE name = 'Bơ Booth';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '3kg', 165000, 20
FROM products
WHERE name = 'Bơ Booth';


-- Hồng sấy dẻo

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '150g', 70000, 40
FROM products
WHERE name = 'Hồng sấy dẻo Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 110000, 30
FROM products
WHERE name = 'Hồng sấy dẻo Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 155000, 15
FROM products
WHERE name = 'Hồng sấy dẻo Đà Lạt';


-- Khoai lang sấy dẻo

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 70000, 50
FROM products
WHERE name = 'Khoai lang sấy dẻo Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '300g', 90000, 35
FROM products
WHERE name = 'Khoai lang sấy dẻo Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 135000, 15
FROM products
WHERE name = 'Khoai lang sấy dẻo Đà Lạt';


-- Chuối Laba

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 75000, 45
FROM products
WHERE name = 'Chuối Laba sấy dẻo';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 135000, 25
FROM products
WHERE name = 'Chuối Laba sấy dẻo';


-- Dâu tằm sấy dẻo

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '150g', 80000, 40
FROM products
WHERE name = 'Dâu tằm sấy dẻo';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '300g', 145000, 20
FROM products
WHERE name = 'Dâu tằm sấy dẻo';


-- Dâu tây sấy dẻo

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '150g', 95000, 40
FROM products
WHERE name = 'Dâu tây sấy dẻo';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '300g', 175000, 20
FROM products
WHERE name = 'Dâu tây sấy dẻo';


-- Mứt dâu

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 45000, 50
FROM products
WHERE name = 'Mứt dâu tây Đà Lạt';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 80000, 25
FROM products
WHERE name = 'Mứt dâu tây Đà Lạt';


-- Hạt mắc ca

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 120000, 35
FROM products
WHERE name = 'Hạt mắc ca Lâm Đồng';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 230000, 20
FROM products
WHERE name = 'Hạt mắc ca Lâm Đồng';


-- Hạt điều

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '200g', 85000, 40
FROM products
WHERE name = 'Hạt điều rang muối';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 190000, 20
FROM products
WHERE name = 'Hạt điều rang muối';


-- Tiêu đen Đắk Song

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '250g', 70000, 40
FROM products
WHERE name = 'Tiêu đen Đắk Song';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500g', 130000, 25
FROM products
WHERE name = 'Tiêu đen Đắk Song';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '1kg', 240000, 10
FROM products
WHERE name = 'Tiêu đen Đắk Song';


-- Nước mắm

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '500ml', 105000, 40
FROM products
WHERE name = 'Nước mắm Phan Thiết truyền thống';

INSERT INTO product_variants
(product_id, variant_name, price, stock)
SELECT id, '650ml', 125000, 30
FROM products
WHERE name = 'Nước mắm Phan Thiết truyền thống';


-- =========================================================
-- 15. ĐƠN HÀNG MẪU #1
-- Nguyễn Văn A
-- Trạng thái: processing
-- =========================================================

INSERT INTO orders
(
    user_id,
    receiver_name,
    phone,
    shipping_address,
    note,
    payment_method,
    payment_status,
    shipping_fee,
    total_amount,
    status
)
SELECT
    id,
    'Nguyễn Văn A',
    '0900000001',
    'Đà Lạt, Lâm Đồng',
    'Đơn mẫu để kiểm tra luồng xử lý đơn hàng.',
    'cod',
    'unpaid',
    0,
    0,
    'processing'
FROM users
WHERE email = 'khacha@gmail.com';


-- =========================================================
-- 16. ĐƠN HÀNG MẪU #2
-- Trần Thị B
-- Trạng thái: delivered
-- =========================================================

INSERT INTO orders
(
    user_id,
    receiver_name,
    phone,
    shipping_address,
    note,
    payment_method,
    payment_status,
    shipping_fee,
    total_amount,
    status
)
SELECT
    id,
    'Trần Thị B',
    '0900000002',
    'Bảo Lộc, Lâm Đồng',
    'Đơn mẫu để kiểm tra lịch sử đơn hàng.',
    'cod',
    'paid',
    0,
    0,
    'delivered'
FROM users
WHERE email = 'khachb@gmail.com';


-- =========================================================
-- 17. CHI TIẾT ĐƠN #1
-- Nguyễn Văn A:
-- 1 x 1kg Cà phê Arabica
-- 2 x 1kg Thanh long
-- =========================================================

INSERT INTO order_items
(
    order_id,
    variant_id,
    quantity,
    price_at_order,
    product_name,
    variant_name,
    image_url
)
SELECT
    o.id,
    v.id,
    1,
    v.price,
    p.name,
    v.variant_name,
    p.image_url
FROM orders o
JOIN users u
    ON u.id = o.user_id
JOIN product_variants v
    ON v.variant_name = '1kg'
JOIN products p
    ON p.id = v.product_id
WHERE u.email = 'khacha@gmail.com'
  AND o.status = 'processing'
  AND p.name = 'Cà phê Arabica Cầu Đất';


INSERT INTO order_items
(
    order_id,
    variant_id,
    quantity,
    price_at_order,
    product_name,
    variant_name,
    image_url
)
SELECT
    o.id,
    v.id,
    2,
    v.price,
    p.name,
    v.variant_name,
    p.image_url
FROM orders o
JOIN users u
    ON u.id = o.user_id
JOIN product_variants v
    ON v.variant_name = '1kg'
JOIN products p
    ON p.id = v.product_id
WHERE u.email = 'khacha@gmail.com'
  AND o.status = 'processing'
  AND p.name = 'Thanh long ruột đỏ Hàm Thuận Nam';


-- =========================================================
-- 18. CHI TIẾT ĐƠN #2
-- Trần Thị B:
-- 1 x 50 túi Trà Atiso
-- 1 x 250g Hạt mắc ca
-- =========================================================

INSERT INTO order_items
(
    order_id,
    variant_id,
    quantity,
    price_at_order,
    product_name,
    variant_name,
    image_url
)
SELECT
    o.id,
    v.id,
    1,
    v.price,
    p.name,
    v.variant_name,
    p.image_url
FROM orders o
JOIN users u
    ON u.id = o.user_id
JOIN product_variants v
    ON v.variant_name = '50 túi'
JOIN products p
    ON p.id = v.product_id
WHERE u.email = 'khachb@gmail.com'
  AND o.status = 'delivered'
  AND p.name = 'Trà Atiso Đà Lạt';


INSERT INTO order_items
(
    order_id,
    variant_id,
    quantity,
    price_at_order,
    product_name,
    variant_name,
    image_url
)
SELECT
    o.id,
    v.id,
    1,
    v.price,
    p.name,
    v.variant_name,
    p.image_url
FROM orders o
JOIN users u
    ON u.id = o.user_id
JOIN product_variants v
    ON v.variant_name = '250g'
JOIN products p
    ON p.id = v.product_id
WHERE u.email = 'khachb@gmail.com'
  AND o.status = 'delivered'
  AND p.name = 'Hạt mắc ca Lâm Đồng';


-- =========================================================
-- 19. TÍNH PHÍ SHIP + TỔNG TIỀN
--
-- Quy tắc:
-- subtotal > 500.000đ => miễn phí ship
-- subtotal <= 500.000đ => 30.000đ
-- =========================================================

UPDATE orders o
JOIN
(
    SELECT
        order_id,
        SUM(quantity * price_at_order) AS subtotal
    FROM order_items
    GROUP BY order_id
) t
    ON o.id = t.order_id
SET
    o.shipping_fee =
        IF(t.subtotal > 500000, 0, 30000),

    o.total_amount =
        t.subtotal + IF(t.subtotal > 500000, 0, 30000);


-- =========================================================
-- 20. ĐƠN ĐÃ GIAO + COD => ĐÃ THANH TOÁN
-- =========================================================

UPDATE orders
SET payment_status = 'paid'
WHERE status = 'delivered'
  AND payment_method = 'cod';


-- =========================================================
-- 21. NHẬT KÝ ĐƠN HÀNG MẪU
-- =========================================================

INSERT INTO order_events
(
    order_id,
    user_id,
    event,
    from_value,
    to_value
)
SELECT
    o.id,
    u.id,
    'status',
    'pending',
    'processing'
FROM orders o
JOIN users u
    ON u.email = 'admin@dacsanlamdong.vn'
WHERE o.user_id = (
    SELECT id
    FROM users
    WHERE email = 'khacha@gmail.com'
)
AND o.status = 'processing';


INSERT INTO order_events
(
    order_id,
    user_id,
    event,
    from_value,
    to_value
)
SELECT
    o.id,
    u.id,
    'status',
    'processing',
    'delivered'
FROM orders o
JOIN users u
    ON u.email = 'admin@dacsanlamdong.vn'
WHERE o.user_id = (
    SELECT id
    FROM users
    WHERE email = 'khachb@gmail.com'
)
AND o.status = 'delivered';


-- =========================================================
-- 22. BẬT LẠI KIỂM TRA KHÓA NGOẠI
-- =========================================================

-- =========================================================
-- BÀI VIẾT CÂU CHUYỆN ĐẶC SẢN (6 bài mẫu, có ghi nguồn)
-- =========================================================

INSERT INTO stories (slug, title, excerpt, content, region, is_published, created_at) VALUES
  ('cau-dat-ca-phe-arabica-trong-suong', 'Cầu Đất: nơi cà phê Arabica lớn lên trong sương', 'Ở độ cao khoảng 1.600 mét, những triền đồi Cầu Đất phủ sương mỗi sáng và nuôi lớn những hạt Arabica chua thanh, thơm dịu.', 'Cách trung tâm Đà Lạt khoảng 25 km, Cầu Đất nằm ở độ cao khoảng 1.600 mét so với mực nước biển. Những buổi sáng ở đây thường bắt đầu bằng sương mù phủ trắng các triền đồi, rồi nắng lên mỏng và se lạnh. Chính khí hậu mát quanh năm ấy đã khiến nơi này được người Pháp chọn làm vùng thử nghiệm cây trồng từ rất sớm.\n\n## Từ đồi chè của người Pháp đến những vườn cà phê\n\nCầu Đất gắn với một cột mốc nổi tiếng: nhà máy chè được xây dựng từ năm 1927, được nhiều báo gọi là sở trà đầu tiên của xứ Đông Dương. Từ khoảng thập niên 1920, người Pháp cũng đưa các giống cà phê Arabica đến vùng cao nguyên này để trồng thử, và cây bén rễ rất tốt trên đất đồi mát lạnh.\n\n> Arabica ưa độ cao và khí hậu mát, nên quả thường chín chậm và cho hương vị tinh tế hơn.\n\n## Vì sao hạt Arabica Cầu Đất được yêu thích\n\n- Độ cao lớn và khí hậu mát giúp cây phát triển chậm, hạt tích tụ nhiều hương thơm.\n- Quả Arabica thường được thu hái khi chín đỏ; sản phẩm "rang mộc" giữ nguyên hương vị tự nhiên của hạt.\n- Hậu vị nhẹ, chua thanh và ít đắng, hợp với người thích cà phê pha phin hoặc pha máy.\n\nMỗi gói cà phê Cầu Đất trên cửa hàng đều ghi rõ vùng sản xuất, để bạn biết hương vị trong tách của mình đến từ đâu.\n\n## Nguồn tham khảo\n\n- Sở trà đầu tiên của xứ Đông Dương — https://www.sggp.org.vn/so-tra-dau-tien-cua-xu-dong-duong-post850083.html\n- Đồi chè Cầu Đất, từ nông trường chè của người Pháp đến điểm check in tại Đà Lạt — https://baovanhoa.vn/du-lich/doi-che-cau-dat-tu-nong-truong-che-cua-nguoi-phap-den-diem-check-in-sieu-hot-tai-da-lat-216551.html\n- Cà phê Arabica: "Hạt ngọc nâu" của Lâm Đồng — https://tapchicongthuong.vn/magazine/ca-phe-arabica-hat-ngoc-nau-cua-lam-dong-100661.htm', 'Cầu Đất, Lâm Đồng', 1, DATE_SUB(NOW(), INTERVAL 6 DAY));

INSERT INTO stories (slug, title, excerpt, content, region, is_published, created_at) VALUES
  ('bao-loc-huong-tra-tren-dat-do-bazan', 'Bảo Lộc: hương trà trên đất đỏ bazan', 'Những đồi chè xanh trải dài trên nền đất đỏ bazan đã làm nên tên tuổi trà Bảo Lộc, từ chè xanh truyền thống đến trà Ô long dịu hậu.', 'Bảo Lộc nằm ở phía tây nam của cao nguyên Lâm Viên, nơi những đồi chè xanh trải dài trên nền đất đỏ bazan. Khí hậu mát mẻ, mưa nhiều và độ cao hơn 800 mét tạo nên điều kiện rất hợp cho cây chè phát triển.\n\n## Hành trình của cây chè\n\nCây chè đến vùng đất này từ thời Pháp thuộc. Sau những thử nghiệm đầu tiên ở khu vực Cầu Đất, nghề trồng chè lan dần sang Bảo Lộc và Di Linh vào khoảng thập niên 1930. Từ đó, người dân nơi đây gắn bó với cây chè qua nhiều thế hệ, và Bảo Lộc dần được biết đến như một thủ phủ của trà và cà phê trên cao nguyên.\n\n> Một tách trà ngon bắt đầu từ búp non hái đúng lúc và đôi tay biết chọn.\n\n## Trà Ô long và những dòng trà đặc sản\n\nBên cạnh chè xanh truyền thống, vùng đất này còn nổi tiếng với trà Ô long, trà ướp hương và nhiều dòng trà mang thương hiệu địa phương. Trà Ô long Bảo Lộc có hương thơm nhẹ, vị chát dịu và hậu ngọt, thích hợp cho những buổi chiều se lạnh.\n\nCửa hàng chọn những sản phẩm trà có nguồn gốc rõ ràng từ vùng Bảo Lộc và ghi rõ khu vực sản xuất để bạn yên tâm khi thưởng thức.\n\n## Nguồn tham khảo\n\n- Hương sắc B''Lao — https://nhandan.vn/huong-sac-blao-post446931.html\n- Khám phá Nhà máy Chè 1927 — dấu ấn trăm năm giữa cao nguyên Lâm Đồng — https://baovanhoa.vn/du-lich/kham-pha-nha-may-che-1927-dau-an-tram-nam-giua-cao-nguyen-lam-dong-171188.html\n- Trà B''Lao: hành trình từ đồi trà cao nguyên đến thương hiệu văn hóa du lịch của Lâm Đồng — https://thuonghieucongluan.com.vn/tra-b-lao-hanh-trinh-tu-doi-tra-cao-nguyen-den-thuong-hieu-van-hoa-du-lich-cua-lam-dong-a318851.html', 'Bảo Lộc, Lâm Đồng', 1, DATE_SUB(NOW(), INTERVAL 5 DAY));

INSERT INTO stories (slug, title, excerpt, content, region, is_published, created_at) VALUES
  ('da-lat-dau-tay-atiso-va-nhung-nha-kinh', 'Đà Lạt: dâu tây, atiso và những nhà kính trong sương', 'Ở độ cao khoảng 1.500 mét, Đà Lạt mát quanh năm. Khí hậu ấy nuôi lớn atiso, dâu tây và cả một nghề làm trà, làm mứt đặc sản.', 'Ở độ cao khoảng 1.500 mét, Đà Lạt có khí hậu mát quanh năm, điều rất hiếm ở vùng nhiệt đới. Từ đầu thế kỷ 20, người Pháp đã chọn nơi này làm chốn nghỉ dưỡng và đưa vào nhiều loại cây của xứ lạnh, từ rau, hoa đến trái cây.\n\n## Atiso, loài hoa tím làm nên thức uống bình dị\n\nAtiso được du nhập vào Đà Lạt từ thời Pháp thuộc và nhanh chóng thích nghi với khí hậu nơi đây. Những cánh đồng atiso ở các vùng như Thái Phiên, Trại Mát hay Xuân Trường là một nét rất riêng của cao nguyên. Từ búp hoa, thân và lá, người dân làm ra trà atiso, một thức uống thanh mát được nhiều người ưa chuộng.\n\n## Dâu tây và nghề làm mứt\n\nDâu tây cũng là loại quả gắn bó lâu năm với Đà Lạt. Theo các tài liệu báo chí, cây dâu tây được người Pháp đưa đến đây vào khoảng thập niên 1940, và ngày nay nhiều nhà vườn trồng trong nhà kính để chủ động mùa vụ. Từ những trái dâu chín mọng, người dân chế biến thành mứt dâu, dâu sấy dẻo và nhiều món quà đặc sản khác.\n\n> Mùa nào thức nấy, vị ngọt của cao nguyên nằm trong từng trái chín.\n\nTrên cửa hàng, bạn có thể tìm thấy trà atiso, dâu tây tươi, mứt dâu, hồng sấy dẻo cùng nhiều sản phẩm khác từ vùng đất này, mỗi sản phẩm đều ghi rõ nơi sản xuất.\n\n## Nguồn tham khảo\n\n- Nhận biết dâu tây Đà Lạt và dâu tây Trung Quốc — https://plo.vn/nhan-biet-dau-tay-da-lat-va-dau-tay-trung-quoc-post266384.html\n- Atiso — https://mytour.vn/vi/blog/bai-viet/atiso.html\n- The Timeless Magic of Atiso in Đà Lạt''s Memory — https://dalat.app/blog/news/atiso-season-in-dalat-a-tradition-of-resilience\n- Đà Lạt, thành phố của những mộng mơ — https://vnexpress.net/da-lat-thanh-pho-cua-nhung-mong-mo-3100183.html', 'Đà Lạt, Lâm Đồng', 1, DATE_SUB(NOW(), INTERVAL 4 DAY));

INSERT INTO stories (slug, title, excerpt, content, region, is_published, created_at) VALUES
  ('ham-thuan-nam-thanh-long-duoi-nang-gio', 'Hàm Thuận Nam: vườn thanh long dưới nắng gió miền biển', 'Vùng ven biển nhiều nắng, nhiều gió là thủ phủ của thanh long, nơi những vườn cây thắp đèn sáng rực giữa đêm.', 'Hàm Thuận Nam là vùng đất ven biển thuộc khu vực Bình Thuận cũ, nay là một phần của tỉnh Lâm Đồng, cách Phan Thiết khoảng 28 km. Nhiều nắng, nhiều gió, nơi đây trở thành một trong những vùng trồng thanh long nổi tiếng nhất cả nước.\n\n## Thủ phủ thanh long\n\nThanh long được trồng tập trung nhiều ở Hàm Thuận Nam, Hàm Thuận Bắc và Bắc Bình. Quả thanh long của vùng này còn có chỉ dẫn địa lý "Bình Thuận", nghĩa là tên gọi ấy gắn với một vùng sản xuất cụ thể chứ không phải tên chung cho mọi nơi.\n\n> Đêm đến, những vườn thanh long thắp đèn sáng như một thành phố nhỏ giữa đồng.\n\n## Vườn thanh long thắp đèn\n\nỞ nhiều vườn, người trồng thắp đèn vào ban đêm để kích thích cây ra hoa trái vụ. Cảnh những hàng trụ thanh long sáng đèn giữa bóng tối trở thành hình ảnh quen thuộc của vùng đất này, và nhiều du khách đến xem vào khoảng từ tháng 12 đến tháng 3.\n\nThanh long ruột đỏ có vị ngọt thanh, màu đỏ tươi bắt mắt, thích hợp để ăn trực tiếp hoặc làm sinh tố. Cửa hàng ghi rõ vùng sản xuất trên từng sản phẩm để bạn biết trái thanh long trên bàn mình đến từ đâu.\n\n## Nguồn tham khảo\n\n- Hàm Thuận Nam có điều gì đặc biệt? — https://mytour.vn/vi/blog/bai-viet/kham-pha-ham-thuan-nam-duoi-anh-nang-va-con-gio-cua-binh-thuan.html\n- Thanh long Chính vụ tiêu thụ ổn định — https://vnbusiness.vn/thanh-long-chinh-vu-tieu-thu-on-dinh.html\n- Quy chế quản lý và sử dụng chỉ dẫn địa lý "Bình Thuận" dùng cho quả thanh long — https://caselaw.vn/van-ban-phap-luat/149832-quyet-dinh-so-76-2015-qd-ubnd-ngay-25-12-2015-ve-quy-che-quan-ly-va-su-dung-chi-dan-dia-ly-binh-thuan-dung-cho-qua-thanh-long-do-tinh-binh-thuan-ban-hanh\n- Vườn thanh long Bình Thuận — https://mia.vn/cam-nang-du-lich/vuon-thanh-long-binh-thuan-16815', 'Hàm Thuận Nam, Lâm Đồng', 1, DATE_SUB(NOW(), INTERVAL 3 DAY));

INSERT INTO stories (slug, title, excerpt, content, region, is_published, created_at) VALUES
  ('phan-thiet-nuoc-mam-va-huong-vi-lang-chai', 'Phan Thiết: nước mắm và hương vị của làng chài', 'Hơn 300 năm lịch sử của nghề làm nước mắm, từ những mẻ cá cơm ủ chượp trong thùng gỗ đến giọt nước màu cánh gián thơm đậm.', 'Nằm bên bờ biển phía đông nam, Phan Thiết nay thuộc tỉnh Lâm Đồng và từ lâu đã là một làng chài nhộn nhịp. Theo nhiều tài liệu, nghề làm nước mắm ở đây có lịch sử hơn 300 năm, gắn với những chuyến ghe ra khơi đánh cá cơm.\n\n## Từ cá cơm đến giọt nước mắm\n\nNước mắm truyền thống được làm từ cá cơm và muối biển. Cá được trộn muối rồi ủ chượp trong thùng gỗ hoặc lu, thường kéo dài từ 12 đến 18 tháng để cá chín và tan thành nước. Giọt nước mắm cuối cùng có màu nâu đỏ óng như màu cánh gián, vị đậm đà và hậu ngọt.\n\n> Mười hai tháng chờ đợi trong thùng gỗ để có một chén nước chấm đậm đà.\n\n## Tên gọi gắn với địa danh\n\nNước mắm Phan Thiết có chỉ dẫn địa lý riêng, cho thấy tên gọi này gắn với một vùng sản xuất và cách làm truyền thống cụ thể. Khi chọn mua, bạn nên đọc kỹ nhãn mác, ưu tiên sản phẩm ghi rõ nơi sản xuất và thành phần.\n\nTrên cửa hàng, nước mắm được bán theo từng dung tích rõ ràng, kèm thông tin vùng sản xuất để bạn yên tâm khi chọn.\n\n## Nguồn tham khảo\n\n- Phát triển thương hiệu nước mắm Phan Thiết — https://nhandan.vn/phat-trien-thuong-hieu-nuoc-mam-phan-thiet-post940809.html\n- Làng nghề nước mắm Phan Thiết hơn 200 năm hình thành và phát triển — https://moit.gov.vn/tu-hao-hang-viet-nam/lang-nghe-nuoc-mam-phan-thiet-hon-200-nam-hinh-thanh-va-phat.html\n- Nước mắm Phan Thiết và hành trình giữ vững thương hiệu — https://baolamdong.vn/nuoc-mam-phan-thiet-va-hanh-trinh-giu-vung-thuong-hieu-393021.html\n- Quy chế quản lý và sử dụng chỉ dẫn địa lý "Phan Thiết" dùng cho sản phẩm nước mắm — https://caselaw.vn/van-ban-phap-luat/153386-quyet-dinh-so-37-2015-qd-ubnd-ngay-14-08-2015-ve-quy-che-quan-ly-va-su-dung-chi-dan-dia-ly-phan-thiet-dung-cho-san-pham-nuoc-mam-do-tinh-binh-thuan-ban-hanh', 'Phan Thiết, Lâm Đồng', 1, DATE_SUB(NOW(), INTERVAL 2 DAY));

INSERT INTO stories (slug, title, excerpt, content, region, is_published, created_at) VALUES
  ('dak-song-vi-cay-thom-tu-dat-do-bazan', 'Đắk Song: vị cay thơm từ đất đỏ bazan', 'Trên nền đất đỏ bazan của vùng Đắk Nông cũ, cây hồ tiêu cho những hạt cay nồng và thơm đặc trưng, thu hoạch rộ vào mùa khô.', 'Đắk Song thuộc khu vực Đắk Nông cũ, nay là một phần của tỉnh Lâm Đồng. Đây là vùng đất đỏ bazan màu mỡ, nơi cây hồ tiêu đã gắn bó với người dân từ nhiều chục năm nay.\n\n## Cây tiêu trên đất đỏ\n\nTheo các nguồn báo chí địa phương, Đắk Nông bắt đầu trồng hồ tiêu từ khoảng thập niên 1980, và đất bazan giàu khoáng chất giúp cây cho hạt chắc, cay và thơm. Hạt tiêu thường được thu hoạch rộ vào mùa khô, khoảng từ tháng 1 đến tháng 4, khi những chùm tiêu chín dần trên các trụ sống xanh.\n\n> Hạt tiêu nhỏ nhưng mang trong mình cả mùi đất, nắng và công sức của người trồng.\n\n## Vì sao tiêu đen Đắk Song được nhiều người chọn\n\n- Hạt tiêu đen nguyên hạt giữ trọn mùi thơm khi xay mới.\n- Vị cay nồng, thơm đặc trưng, hợp để ướp thịt, nấu súp hoặc rắc lên món ăn.\n- Vùng này có nhãn hiệu tập thể "Hồ tiêu Đắk Song" dành cho sản phẩm của địa phương.\n\nĐể giữ được hương thơm, bạn nên bảo quản tiêu ở nơi khô ráo, trong hũ kín và tránh ánh nắng.\n\n## Nguồn tham khảo\n\n- Hạt tiêu đen — sản vật được du khách lựa chọn làm quà tặng khi đến Đắk Nông — https://moit.gov.vn/tu-hao-hang-viet-nam/hat-tieu-den-san-vat-duoc-du-khach-lua-chon-lam-qua-tang-khi-den-dak-nong.html\n- Đắk Nông hướng đến sản xuất hồ tiêu bền vững — https://nhandan.vn/dak-nong-huong-den-san-xuat-ho-tieu-ben-vung-post819639.html\n- Vị thế lớn của Đắk Nông trong ngành hàng hồ tiêu Việt Nam — https://baolamdong.vn/vi-the-lon-cua-dak-nong-trong-nganh-hang-ho-tieu-viet-nam-234032.html', 'Đắk Song, Lâm Đồng', 1, DATE_SUB(NOW(), INTERVAL 1 DAY));

SET FOREIGN_KEY_CHECKS = 1;


-- =========================================================
-- 23. KIỂM TRA DATABASE SAU KHI IMPORT
-- =========================================================

SELECT
    'Database dacsanlamdong da tao va nap du lieu thanh cong.'
    AS result;

SELECT
    COUNT(*) AS so_tai_khoan
FROM users;

SELECT
    COUNT(*) AS so_danh_muc
FROM categories;

SELECT
    COUNT(*) AS so_san_pham
FROM products;

SELECT
    COUNT(*) AS so_quy_cach
FROM product_variants;

SELECT
    COUNT(*) AS so_don_hang
FROM orders;

SELECT
    COUNT(*) AS so_chi_tiet_don_hang
FROM order_items;

SELECT
    COUNT(*) AS so_bang_gio_hang
FROM cart_items;

SELECT
    COUNT(*) AS so_nhat_ky_don_hang
FROM order_events;

SELECT
    COUNT(*) AS so_rang_buoc_check
FROM information_schema.check_constraints
WHERE constraint_schema = 'dacsanlamdong';