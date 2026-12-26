from typing import Any, Literal, Optional

from pydantic import AwareDatetime, BaseModel, Field


class ParsedTransaction(BaseModel):
    """What the AI model must return for a recording."""

    title: str
    amount: float = Field(ge=0)
    category: str
    merchant: Optional[str] = None
    payment_source: Optional[str] = None
    # Required: guessing "expense" would subtract income from a balance.
    transaction_type: Literal["expense", "income"]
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
    # Id of the account this entry counts towards, if any.
    balance_account: Optional[str] = Field(default=None, max_length=100)
    transaction_type: Literal["expense", "income"] = "expense"
    paid_by: Optional[str] = Field(default=None, max_length=200)
    related_note: Optional[str] = Field(default=None, max_length=500)
    source: Literal["voice", "manual"] = "manual"
    created_at: Optional[AwareDatetime] = None


class Profile(BaseModel):
    """The app's accounts, budgets and preferences, restored on a new phone."""

    profile: dict[str, Any] = Field(max_length=50)
    # The revision this copy was merged from; none if there was no profile yet.
    seen: Optional[str] = Field(default=None, max_length=64)
