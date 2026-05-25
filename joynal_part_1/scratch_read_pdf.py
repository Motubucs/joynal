import PyPDF2
import sys

def main(pdf_path):
    try:
        with open(pdf_path, 'rb') as file:
            reader = PyPDF2.PdfReader(file)
            text = ''
            for i, page in enumerate(reader.pages):
                page_text = page.extract_text()
                text += f'--- Page {i+1} ---\n{page_text}\n\n'
            
            with open('pdf_content.txt', 'w', encoding='utf-8') as out:
                out.write(text)
            print("Successfully extracted text to pdf_content.txt")
    except Exception as e:
        print(f"Error: {e}")

if __name__ == '__main__':
    main(sys.argv[1])
