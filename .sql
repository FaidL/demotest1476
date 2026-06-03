-- =====================================================
-- База данных для интернет-магазина обуви
-- Демо-экзамен: 3 нормальная форма, ссылочная целостность
-- =====================================================

-- Создание таблицы ролей пользователей
CREATE TABLE IF NOT EXISTS user_roles (
    role_id SERIAL PRIMARY KEY,
    role_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Создание таблицы категорий товаров (иерархическая)
CREATE TABLE IF NOT EXISTS categories (
    category_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    parent_id INTEGER REFERENCES categories(category_id) ON DELETE SET NULL,
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Создание таблицы клиентов
CREATE TABLE IF NOT EXISTS customers (
    customer_id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    phone VARCHAR(20),
    email VARCHAR(100) UNIQUE,
    address TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Создание таблицы пользователей системы
CREATE TABLE IF NOT EXISTS users (
    user_id SERIAL PRIMARY KEY,
    login VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role_id INTEGER NOT NULL REFERENCES user_roles(role_id),
    customer_id INTEGER REFERENCES customers(customer_id) ON DELETE SET NULL,
    is_active BOOLEAN DEFAULT TRUE,
    last_login TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Создание таблицы товаров
CREATE TABLE IF NOT EXISTS products (
    product_id SERIAL PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    category_id INTEGER REFERENCES categories(category_id),
    stock INTEGER NOT NULL DEFAULT 0 CHECK (stock >= 0),
    price DECIMAL(10, 2) NOT NULL CHECK (price >= 0),
    image_url TEXT,
    description TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Создание таблицы заказов
CREATE TABLE IF NOT EXISTS orders (
    order_id SERIAL PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customers(customer_id),
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(50) DEFAULT 'new',
    total_amount DECIMAL(12, 2) DEFAULT 0,
    shipping_address TEXT,
    tracking_number VARCHAR(100),
    notes TEXT,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Создание таблицы позиций заказа
CREATE TABLE IF NOT EXISTS order_items (
    item_id SERIAL PRIMARY KEY,
    order_id INTEGER NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id INTEGER NOT NULL REFERENCES products(product_id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    price_at_time DECIMAL(10, 2) NOT NULL CHECK (price_at_time >= 0),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Индексы для оптимизации запросов
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_name ON products(name);
CREATE INDEX idx_orders_customer ON orders(customer_id);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_date ON orders(order_date);
CREATE INDEX idx_order_items_order ON order_items(order_id);
CREATE INDEX idx_order_items_product ON order_items(product_id);
CREATE INDEX idx_users_login ON users(login);
CREATE INDEX idx_customers_email ON customers(email);

-- =====================================================
-- Триггер для обновления updated_at
-- =====================================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_customers_updated_at BEFORE UPDATE ON customers
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_products_updated_at BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_orders_updated_at BEFORE UPDATE ON orders
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- Триггер для автоматического подсчета суммы заказа
-- =====================================================
CREATE OR REPLACE FUNCTION update_order_total()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE orders 
    SET total_amount = (
        SELECT COALESCE(SUM(quantity * price_at_time), 0)
        FROM order_items
        WHERE order_id = NEW.order_id
    )
    WHERE order_id = NEW.order_id;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_order_total_after_insert
    AFTER INSERT ON order_items
    FOR EACH ROW EXECUTE FUNCTION update_order_total();

CREATE TRIGGER update_order_total_after_delete
    AFTER DELETE ON order_items
    FOR EACH ROW EXECUTE FUNCTION update_order_total();

-- =====================================================
-- Начальные данные (импорт из файлов)
-- =====================================================

-- Роли пользователей
INSERT INTO user_roles (role_name, description) VALUES
('admin', 'Полный доступ к системе'),
('manager', 'Управление товарами и заказами'),
('customer', 'Покупка товаров'),
('guest', 'Только просмотр товаров');

-- Категории товаров
INSERT INTO categories (name, parent_id, sort_order) VALUES
('Спортивная', NULL, 1),
('Классическая', NULL, 2),
('Зимняя', NULL, 3),
('Детская', NULL, 4),
('Кроссовки', 1, 1),
('Беговые', 1, 2);

-- Клиенты (данные для импорта)
INSERT INTO customers (full_name, phone, email) VALUES
('Иванов Иван Иванович', '+7 (999) 123-45-67', 'ivanov@example.com'),
('Петров Петр Петрович', '+7 (999) 234-56-78', 'petrov@example.com'),
('Сидорова Анна Сергеевна', '+7 (999) 345-67-89', 'sidorova@example.com'),
('Козлов Дмитрий Алексеевич', '+7 (999) 456-78-90', 'kozlov@example.com'),
('Морозова Екатерина Владимировна', '+7 (999) 567-89-01', 'morozova@example.com');

-- Пользователи системы
INSERT INTO users (login, password_hash, role_id, customer_id) VALUES
('admin', '5e884898da28047151d0e56f8dc6292773603d0d6aabbdd62a11ef721d1542d8', 1, NULL), -- 'password' в bcrypt
('manager', '5e884898da28047151d0e56f8dc6292773603d0d6aabbdd62a11ef721d1542d8', 2, NULL),
('customer1', '5e884898da28047151d0e56f8dc6292773603d0d6aabbdd62a11ef721d1542d8', 3, 1),
('customer2', '5e884898da28047151d0e56f8dc6292773603d0d6aabbdd62a11ef721d1542d8', 3, 2);

-- Товары (импорт из файла products.csv)
INSERT INTO products (name, category_id, stock, price, image_url, description) VALUES
('Кроссовки Adidas Ultraboost', 1, 100, 5999.00, 'https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=200', 'Легкие и удобные кроссовки для бега'),
('Туфли классические мужские', 2, 50, 4999.00, 'https://images.unsplash.com/photo-1543163521-1bf539c16dd2?w=200', 'Классические туфли из натуральной кожи'),
('Ботинки зимние утепленные', 3, 30, 7999.00, 'https://images.unsplash.com/photo-1608256246200-53e635b5b65f?w=200', 'Зимние ботинки с мехом, до -30°C'),
('Кроссовки Nike Air Max', 1, 75, 6999.00, NULL, 'Спортивные кроссовки с воздушной подушкой'),
('Сапоги женские демисезонные', 2, 45, 5499.00, NULL, 'Удобные сапоги на низком ходу'),
('Кеды Converse', 1, 120, 3999.00, NULL, 'Классические кеды на каждый день'),
('Сандалии детские', 4, 60, 1999.00, NULL, 'Легкие сандалии для детей'),
('Лоферы мужские', 2, 35, 4599.00, NULL, 'Удобная обувь для офиса'),
('Ботинки Timberland', 3, 25, 8999.00, NULL, 'Утепленные ботинки из нубука'),
('Шлепанцы пляжные', 1, 150, 999.00, NULL, 'Легкие шлепанцы для пляжа');

-- Заказы (импорт из файла orders.csv)
INSERT INTO orders (customer_id, order_date, status, total_amount, shipping_address) VALUES
(1, '2024-01-15 10:30:00', 'delivered', 11998.00, 'г. Москва, ул. Ленина, д. 1'),
(2, '2024-01-20 14:15:00', 'processing', 4999.00, 'г. Санкт-Петербург, Невский пр., д. 10'),
(3, '2024-01-25 09:45:00', 'new', 15998.00, 'г. Казань, ул. Баумана, д. 5'),
(1, '2024-02-01 16:20:00', 'processing', 3999.00, 'г. Москва, ул. Ленина, д. 1'),
(4, '2024-02-05 11:00:00', 'new', 8999.00, 'г. Новосибирск, Красный пр., д. 20'),
(5, '2024-02-10 13:30:00', 'cancelled', 5499.00, 'г. Екатеринбург, ул. Малышева, д. 15');

-- Позиции заказов
INSERT INTO order_items (order_id, product_id, quantity, price_at_time) VALUES
(1, 1, 2, 5999.00),
(2, 2, 1, 4999.00),
(3, 3, 2, 7999.00),
(4, 6, 1, 3999.00),
(5, 9, 1, 8999.00),
(6, 5, 1, 5499.00);

-- =====================================================
-- Пользовательские функции и представления
-- =====================================================

-- Представление: Активные товары с информацией о категории
CREATE OR REPLACE VIEW v_active_products AS
SELECT 
    p.product_id,
    p.name,
    c.name AS category_name,
    p.stock,
    p.price,
    p.image_url,
    p.description
FROM products p
LEFT JOIN categories c ON p.category_id = c.category_id
WHERE p.is_active = TRUE AND p.stock > 0;

-- Представление: Заказы с деталями клиентов
CREATE OR REPLACE VIEW v_orders_details AS
SELECT 
    o.order_id,
    c.full_name AS customer_name,
    c.phone,
    c.email,
    o.order_date,
    o.status,
    o.total_amount,
    o.shipping_address,
    COUNT(oi.item_id) AS items_count,
    SUM(oi.quantity) AS total_items
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
LEFT JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY o.order_id, c.full_name, c.phone, c.email, o.order_date, o.status, o.total_amount, o.shipping_address;

-- Функция: Получить популярные товары
CREATE OR REPLACE FUNCTION get_popular_products(limit_count INTEGER DEFAULT 10)
RETURNS TABLE (
    product_id INTEGER,
    product_name VARCHAR,
    total_quantity BIGINT,
    total_revenue NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.product_id,
        p.name AS product_name,
        COALESCE(SUM(oi.quantity), 0)::BIGINT AS total_quantity,
        COALESCE(SUM(oi.quantity * oi.price_at_time), 0) AS total_revenue
    FROM products p
    LEFT JOIN order_items oi ON p.product_id = oi.product_id
    GROUP BY p.product_id, p.name
    ORDER BY total_quantity DESC
    LIMIT limit_count;
END;
$$ LANGUAGE plpgsql;

-- Функция: Уменьшить остаток товара при создании заказа
CREATE OR REPLACE FUNCTION decrease_product_stock()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE products 
    SET stock = stock - NEW.quantity,
        updated_at = CURRENT_TIMESTAMP
    WHERE product_id = NEW.product_id;
    
    -- Проверка на отрицательный остаток
    IF (SELECT stock FROM products WHERE product_id = NEW.product_id) < 0 THEN
        RAISE EXCEPTION 'Недостаточно товара на складе. Товар ID: %', NEW.product_id;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_stock_before_order
    BEFORE INSERT ON order_items
    FOR EACH ROW
    EXECUTE FUNCTION decrease_product_stock();

-- =====================================================
-- Комментарии к таблицам и полям (документация)
-- =====================================================
COMMENT ON TABLE products IS 'Таблица товаров (обувь)';
COMMENT ON COLUMN products.stock IS 'Количество на складе, не может быть отрицательным';
COMMENT ON TABLE orders IS 'Таблица заказов клиентов';
COMMENT ON COLUMN orders.status IS 'Статус заказа: new, processing, delivered, cancelled';
COMMENT ON TABLE order_items IS 'Позиции заказа (связь многие ко многим с ценой на момент покупки)';