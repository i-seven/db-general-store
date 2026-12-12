import psycopg
import pandas as pd 
import random

conn = psycopg.connect(
    host="localhost",
    port=5432,
    dbname="general_store",
    user="postgres"
)
generated_phones = set()

def generate_phone():
    while True:
        prefixes = ["50", "51", "55", "70", "77", "10", "99"]

        phone = random.choice(prefixes) + ''.join(
            random.choices("0123456789", k=9)
        )

        if phone not in generated_phones:
            generated_phones.add(phone)
            return phone
def generate_customers(count):
    names = pd.read_csv("popular-names/common-forenames-by-country.csv")
    surnames = pd.read_csv("popular-names/common-surnames-by-country.csv")
    names_len = len(names)
    surnames_len = len(surnames)

    with conn.cursor() as cursor:
        for _ in range(count):
            phone_number = generate_phone()
            name = names["Romanized Name"].iloc[random.randrange(0,names_len)]
            surname = surnames["Romanized Name"].iloc[random.randrange(0,surnames_len)]
            cursor.execute(
                "SELECT create_customer(%s, %s)",
                (f"{name} {surname}", phone_number)
            )

            customer_id = cursor.fetchone()[0]

            print("Created customer ID:", customer_id)



def generate_products(count):
  
    products = pd.read_csv("products/products-100000.csv")
    products_len = len(products)
    with conn.cursor() as cursor:
        for _ in range(count):
            number = ''.join(random.choices('0123456789', k=12))
            print(number)
            product_name,price,category = (products[["Name","Price","Category"]].iloc[random.randrange(0,len(products))])
            cursor.execute(
                """
                SELECT create_product(
                    %s::VARCHAR(150),
                    %s::VARCHAR(48),
                    %s::INTEGER,
                    %s::INTEGER,
                    %s::VARCHAR(100)
                )
                """,
                (
                    str(product_name),
                    str(number),
                    int(price),
                    int(price-1),
                    str(category)
                )
            )          
            product_id = cursor.fetchone()[0]

            print("Created Product ID:", product_id)
            
def initialize_inventory(min_stock=10, max_stock=100):
    with conn.cursor() as cursor:
        cursor.execute("SELECT product_id FROM products")

        product_ids = cursor.fetchall()

        for (product_id,) in product_ids:
            quantity = random.randint(min_stock, max_stock)

            cursor.execute(
                "SELECT set_stock_quantity(%s, %s)",
                (product_id, quantity)
            )

    print(f"Initialized inventory for {len(product_ids)} products")


def generate_receipts(count, min_items=1, max_items=5, max_quantity=5):

    with conn.cursor() as cursor:

        # Get existing customers
        cursor.execute("SELECT customer_id FROM customers")
        customers = [row[0] for row in cursor.fetchall()]

        if not customers:
            raise ValueError("No customers available")

        for _ in range(count):

            # Select a random customer
            customer_id = random.choice(customers)

            # Create receipt
            cursor.execute(
                "SELECT create_receipt(%s)",
                (customer_id,)
            )

            receipt_id = cursor.fetchone()[0]

            # Get products with available inventory
            cursor.execute("""
                SELECT p.product_id, p.barcode, s.quantity
                FROM products p
                JOIN storage s ON s.product_id = p.product_id
                WHERE s.quantity > 0
            """)

            available_products = cursor.fetchall()

            if not available_products:
                print("No available inventory. Stopping.")
                break

            # Select random products without duplicates
            item_count = random.randint(
                min_items,
                min(max_items, len(available_products))
            )

            selected_products = random.sample(
                available_products,
                item_count
            )

            for product_id, barcode, stock in selected_products:

                quantity = random.randint(
                    1,
                    min(max_quantity, stock)
                )

                cursor.execute(
                    "SELECT create_order_item(%s, %s, %s, %s)",
                    (product_id, barcode, receipt_id, quantity)
                )

            print(f"Created Receipt ID: {receipt_id}")    
            
try:

    generate_customers(10000)
    generate_products(10000)
    initialize_inventory(100000, 1000000)
    generate_receipts(10000)

    conn.commit()
    print("All data committed successfully!")

except Exception as e:
    conn.rollback()
    print("Transaction failed:", e)

conn.close()  