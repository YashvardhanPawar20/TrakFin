from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field


class ParsedTransaction(BaseModel):
    """What the AI model must return for a recording."""

    title: str
    amount: float = Field(ge=0)
    category: str
    merchant: Optional[str] = None
    payment_source: Optional[str] = None
    transaction_type: Literal["expense", "income"] = "expense"
    paid_by: Optional[str] = None
    related_note: Optional[str] = None
    raw_text: str = ""


class ExpenseWrite(BaseModel):
    """A transaction as edited or entered by hand in the app."""

    title: str = Field(min_length=1, max_length=500)
    amount: Optional[float] = Field(default=None, ge=0, allow_inf_nan=False)
    currency: Optional[str] = Field(default=None, max_length=8)
    category: Optional[str] = Field(default=None, max_length=100)
    merchant: Optional[str] = Field(default=None, max_length=200)
    payment_source: Optional[str] = Field(default=None, max_length=100)
    transaction_type: Literal["expense", "income"] = "expense"
    paid_by: Optional[str] = Field(default=None, max_length=200)
    related_note: Optional[str] = Field(default=None, max_length=500)
    source: Literal["voice", "manual"] = "manual"
    created_at: Optional[datetime] = None
