"""Import every scenario module so its @scenario registrations run."""

from . import cli  # noqa: F401
from . import harness  # noqa: F401
from . import startup  # noqa: F401
from . import editing  # noqa: F401
from . import macros  # noqa: F401
from . import modes  # noqa: F401
from . import project  # noqa: F401
from . import search_result_commands  # noqa: F401
from . import movement  # noqa: F401
from . import editing_commands  # noqa: F401
from . import files  # noqa: F401
from . import file_tree  # noqa: F401
from . import windows  # noqa: F401
from . import session  # noqa: F401
from . import tooling  # noqa: F401
from . import lsp  # noqa: F401
from . import macros_extended  # noqa: F401
from . import ui  # noqa: F401
from . import remaining  # noqa: F401
from . import trace  # noqa: F401
from . import clipboard_mouse  # noqa: F401
from . import d4_sgr_mouse  # noqa: F401
from . import d6_bracketed_paste  # noqa: F401
from . import text_control_characters  # noqa: F401
from . import r9_daily  # noqa: F401
from . import v03_u2_probe  # noqa: F401
