"""Seçenekli alanların değerleri. Veritabanında CHECK kısıtıyla korunur."""

ROLES = ("admin", "clinician")
PARTICIPANT_STATUSES = ("enrolled", "active", "completed", "expired", "withdrawn")
GROUPS = ("saglikli", "hbb", "bilinmiyor")
SEXES = ("K", "E")
TASKS = (
    "object_location",
    "flanker",
    "choice_rt",
    "spatial_span",
    "calibration",
    "shape_copy",
)
PHASES = ("practice", "warmup", "test", "study", "immediate_recall", "delayed_recall")
PLATFORMS = ("ios", "android")
AUDIT_ACTIONS = (
    "create_participant",
    "update_participant",
    "revoke_device",
    "withdraw_participant",
    "reset_pin",
    "delete_participant",
    "create_user",
    "deactivate_user",
    "activate_user",
    "view_report",
    "download_pdf",
    "export_csv",
)


def in_check(column: str, values: tuple[str, ...]) -> str:
    """`column IN ('a', 'b')` biçiminde bir CHECK ifadesi üretir."""
    quoted = ", ".join(f"'{v}'" for v in values)
    return f"{column} IN ({quoted})"
