import google.generativeai as genai
import os
import json
from schemas.expense import ExpenseCreate

# Configure Gemini (Lazy load to ensure .env is ready)
def get_api_key():
    return os.getenv("GEMINI_API_KEY")

def process_audio_file(file_path: str) -> dict:
    api_key = get_api_key()
    
    if not api_key:
        return {
            "title": "Voice Capture (No API Key)",
            "amount": 0.0,
            "category": "Uncategorized",
            "merchant": "Unknown",
            "raw_text": "Gemini API Key missing in backend"
        }

    # Configure on every request (idempotent) or check if configured
    genai.configure(api_key=api_key)

    try:
        # Upload the file to Gemini
        file = genai.upload_file(file_path, mime_type="audio/m4a")

        model = genai.GenerativeModel("gemini-2.5-flash")
        
        prompt = """
        Listen to this audio and extract the transaction details.
        This could be either an EXPENSE (money going out) or INCOME (money coming in).
        
        Return a JSON object with:
        - title (short summary of the transaction)
        - amount (float - always positive)
        - category (string, e.g., Food, Travel, Bills, Salary, Refund, etc.)
        - merchant (string - for expenses: where the money went. For income: source if mentioned)
        - payment_source (string - the account/method: Cash, Card, UPI, Bank name, Wallet, etc. If not mentioned, return null)
        - transaction_type (string - either "expense" or "income")
        - paid_by (string - for income only: who paid you. e.g., "Rahul", "Office", "Amazon Refund". For expense, return null)
        - related_note (string - for contribution/refund tracking, e.g., "contribution for restaurant dinner". Return null if not applicable)
        - raw_text (transcription of what was said)
        
        IMPORTANT - Detect INCOME when you hear keywords like:
        - "received", "got", "got paid"
        - "salary", "payment from"
        - "refund", "cashback"
        - "contribution", "share from"
        - "someone gave", "transferred to me"
        - "credited", "incoming"
        
        Detect EXPENSE when you hear keywords like:
        - "spent", "paid", "bought", "purchased"
        - "at [place]", "for [item]"
        - "bill", "cost", "charged"
        
        Examples:
        - "Got 500 from Rahul in cash" → income, paid_by: "Rahul", payment_source: "Cash"
        - "Received 1000 from office in HDFC" → income, paid_by: "Office", payment_source: "HDFC"
        - "Rahul gave his share 800 for yesterday's dinner" → income, paid_by: "Rahul", related_note: "contribution for dinner"
        - "Coffee at Starbucks 250" → expense
        - "Got refund of 500 from Amazon" → income, paid_by: "Amazon Refund"
        
        If you can't hear anything clearly, return amount 0 and transaction_type "expense".
        """

        result = model.generate_content([file, prompt])
        
        # Parse JSON from the response text
        # Gemini sometimes returns markdown code blocks, strip them
        text = result.text.strip()
        if "```json" in text:
            text = text.split("```json")[1].split("```")[0]
        elif "```" in text:
             text = text.split("```")[1].split("```")[0]

        return json.loads(text)
    except Exception as e:
        print(f"Error processing audio: {e}")
        return {
            "title": "Error Processing Audio",
            "amount": 0.0,
            "category": "Error",
            "merchant": "Unknown",
            "transaction_type": "expense",
            "paid_by": None,
            "related_note": None,
            "raw_text": str(e)
        }
