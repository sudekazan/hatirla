"""Tüm modeller burada içe aktarılır; Alembic ve testler Base.metadata'yı buradan okur."""

from app.models.base import Base

__all__ = ["Base"]
