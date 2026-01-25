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
        Listen to this audio and extract the expense details.
        Return a JSON object with:
        - title (short summary)
        - amount (float)
        - category (string, e.g., Food, Travel, Bills)
        - merchant (string)
        - payment_source (string - extract if mentioned: Cash, Card, UPI, Bank, Wallet, etc. If not mentioned, return null)
        - raw_text (transcription of what was said)
        
        If you can't hear anything clearly, return amount 0.
        For payment_source: Look for keywords like "cash", "card", "credit card", "debit card", "UPI", "GPay", "PhonePe", "Paytm", "bank", "account", etc.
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
            "raw_text": str(e)
        }
