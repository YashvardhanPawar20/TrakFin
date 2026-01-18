from pydantic import BaseModel, Field
from typing import List, Optional
from datetime import datetime


class ExpenseCreate(BaseModel):
    amount: float = Field(..., gt=0)
    currency: str = Field(default="INR")
    merchant: str
    category: str
    type: str  # personal | group
    participants: List[str] = []
    bill_url: Optional[str] = None


class ExpenseDB(ExpenseCreate):
    user_id: str
    created_at: datetime
    updated_at: datetime
