import pandas as pd
import re
import os
from google.cloud import bigquery
from google.oauth2 import service_account

# ====================== 1. CONFIGURATION ======================
# Path to your own service-account key. NEVER commit this file to GitHub.
# Set it as an environment variable instead of hard-coding it:
#   export GOOGLE_APPLICATION_CREDENTIALS="/path/to/your-key.json"
KEY_PATH = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
PROJECT_ID = "jda-k1"   # replace with your own GCP project id
DATASET_ID = "citigo_sales" # dataset for the Citigo project

# Map each source Excel file to its BigQuery table
FILE_TABLE_MAP = {
    "d_customer.xlsx": "d_customer",
    "d_product.xlsx": "d_product",
    "d_product_subcategory.xlsx": "d_product_subcategory",
    "d_sales_territory.xlsx": "d_sales_territory",
    "f_sales.xlsx": "f_sales"
}

# ====================== 2. HÀM TRANSFORM ======================
def to_snake_case(name: str) -> str:
    """Optional helper (not used): 'Product Category' -> 'product_category'"""
    name = re.sub(r"[^0-9a-zA-Z]+", "_", str(name).strip())
    return name.strip("_").lower()

def clean_data(df: pd.DataFrame) -> pd.DataFrame:
    """Làm sạch cơ bản trước khi đẩy lên BigQuery"""
    df = df.loc[:, ~df.columns.astype(str).str.startswith("Unnamed")]
    df = df.dropna(how="all")
    # Column names are kept as in the source (e.g. ProductKey, SalesAmount),
    # because the SQL queries and Power BI model use these names.
    df.columns = [str(c).strip() for c in df.columns]
    
    # Strip khoảng trắng cho các cột chuỗi
    for c in df.select_dtypes(include=["object", "string"]).columns:
        df[c] = df[c].astype("string").str.strip()
        
    return df

# ====================== 3. HÀM LOAD LÊN BIGQUERY ======================
def load_to_bigquery(file_name: str, table_name: str):
    print(f"\n[*] Đang xử lý file: {file_name} -> Bảng: {table_name}")
    
    if not os.path.exists(file_name):
        print(f"❌ Không tìm thấy file {file_name} trong thư mục!")
        return

    # Đọc và làm sạch dữ liệu
    df = pd.read_excel(file_name)
    df_clean = clean_data(df)
    print(f"    Đã đọc xong {df_clean.shape[0]} dòng, {df_clean.shape[1]} cột.")
    
    # Kết nối BigQuery
    if not KEY_PATH:
        raise SystemExit("Set GOOGLE_APPLICATION_CREDENTIALS to the path of your service-account key.")
    credentials = service_account.Credentials.from_service_account_file(KEY_PATH)
    client = bigquery.Client(credentials=credentials, project=PROJECT_ID)
    
    # Tự động tạo Dataset nếu chưa có
    dataset_ref = bigquery.Dataset(f"{PROJECT_ID}.{DATASET_ID}")
    dataset_ref.location = "US"  
    client.create_dataset(dataset_ref, exists_ok=True) 

    # Đẩy dữ liệu
    job_config = bigquery.LoadJobConfig(
        write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
        autodetect=True, 
    )
    
    table_ref = f"{PROJECT_ID}.{DATASET_ID}.{table_name}"
    job = client.load_table_from_dataframe(df_clean, table_ref, job_config=job_config)
    job.result()  
    
    print(f"✅ Đã tải thành công {job.output_rows} dòng vào bảng {table_ref}!")

# ====================== 4. THỰC THI PIPELINE ======================
def main():
    print("=== KHỞI ĐỘNG DATA PIPELINE CHO CITIGO PROJECT ===")
    
    for file_name, table_name in FILE_TABLE_MAP.items():
        load_to_bigquery(file_name, table_name)
        
    print("\n🎉 PIPELINE CHẠY HOÀN TẤT. BẠN CÓ THỂ LÊN BIGQUERY ĐỂ CHECK DỮ LIỆU!")

if __name__ == "__main__":
    main()