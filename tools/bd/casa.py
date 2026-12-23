"""A pasta de trabalho da BD (robôs, passagens, cidade, quadros): fora do Git, porque pesa quase 1 GB."""
import os
from pathlib import Path

CASA = Path(os.environ.get("BD_CASA", Path(__file__).resolve().parents[2] / ".qa" / "bd"))
