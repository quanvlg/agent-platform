import importlib
from types import ModuleType


def load(name: str) -> ModuleType | None:
    try:
        return importlib.import_module(name)
    except ModuleNotFoundError:
        return None


def test_ac1_bo_dau() -> None:
    m = load("slug")
    assert m is not None, "chưa có module slug"
    assert m.slugify("Xin chào") == "xin-chao"
