"""The paths inline Python code writes or deletes, for the guard's gate rule (guard_rules._gate_write).

python_targets(code) parses the code (Python's ast; nothing runs) and returns one Target per call that writes or
deletes a file: open() and io.open() in a writing mode (or a mode it can't read), Path.open in one, write_text,
write_bytes, touch, symlink_to, hardlink_to, a one-argument rename or replace, os and shutil's copies, moves, renames,
links and truncate (their destination), and unlink, rmdir, os.remove, os.unlink, os.rmdir, os.removedirs and
shutil.rmtree (a delete, as is a move's or rename's source). It returns None when the code isn't Python.

Each Target holds the string constants its path expression is built from, with the names in it followed through the
code's assignments (a tuple to a tuple pairwise), for loops (over a literal list, row by row), comprehensions, with-as
bindings and the parameters of the code's own functions (to their call sites' arguments and their defaults), and
`unknown` when part of it can't be known from the code (a parameter no call gives, `sys.argv`, `__file__`): the caller
then treats the call as one that may write any path the code names. A name bound by an import is a module, so `os.path.join(...)` adds only its arguments.
"""
from __future__ import annotations

import ast

WRITE_MODE = set("wax+")
OPEN_FUNCS = {"open", "io.open", "codecs.open"}
OPEN_FLAGS = {"O_WRONLY", "O_RDWR", "O_CREAT", "O_APPEND", "O_TRUNC"}
OS_OPEN = "os.open"
METHOD_WRITES = {"write_text", "write_bytes", "touch", "symlink_to", "hardlink_to"}
METHOD_DELETES = {"unlink", "rmdir"}
METHOD_MOVES = {"rename", "replace"}  # Path's: one argument (str.replace takes two)
METHOD_OPEN = "open"
FUNC_COPIES = {"shutil.copy", "shutil.copy2", "shutil.copyfile", "shutil.copytree", "shutil.copymode",
               "shutil.copystat", "os.link", "os.symlink"}  # (source, destination): the destination is written
FUNC_MOVES = {"shutil.move", "os.rename", "os.replace", "os.renames"}  # the source deleted, the destination written
FUNC_WRITES = {"os.truncate"}
FUNC_DELETES = {"os.remove", "os.unlink", "os.rmdir", "os.removedirs", "shutil.rmtree"}
MODE_KEY = "mode"
DEST_KEYS = ("dst", "dest", "destination")
MAX_DEPTH = 8  # how far a name is followed through assignments
SEQUENCES = (ast.Tuple, ast.List)
FUNCTIONS = (ast.FunctionDef, ast.AsyncFunctionDef)


class Target:
    """One path a call writes or deletes: the string constants of its expression, and whether part of it is unknown."""

    def __init__(self, texts: list[str], unknown: bool, deleting: bool) -> None:
        self.texts = texts
        self.unknown = unknown
        self.deleting = deleting


class _Code:
    def __init__(self, tree: ast.AST) -> None:
        self.bindings: dict[str, list[ast.AST]] = {}
        self.modules: dict[str, str] = {}  # local name -> dotted module or module.function
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for alias in node.names:
                    self.modules[alias.asname or alias.name.split(".")[0]] = alias.name if alias.asname else \
                        alias.name.split(".")[0]
            elif isinstance(node, ast.ImportFrom):
                for alias in node.names:
                    self.modules[alias.asname or alias.name] = f"{node.module or ''}.{alias.name}"
            elif isinstance(node, ast.Assign):
                for target in node.targets:
                    self._bind(target, node.value)
            elif isinstance(node, (ast.AnnAssign, ast.AugAssign)) and node.value is not None:
                self._bind(node.target, node.value)
            elif isinstance(node, ast.NamedExpr):
                self._bind(node.target, node.value)
            elif isinstance(node, (ast.For, ast.AsyncFor, ast.comprehension)):
                if isinstance(node.iter, SEQUENCES):
                    for element in node.iter.elts:  # each row of a literal list binds the target
                        self._bind(node.target, element)
                else:
                    self._bind(node.target, node.iter)
            elif isinstance(node, ast.withitem) and node.optional_vars is not None:
                self._bind(node.optional_vars, node.context_expr)
        self._bind_parameters(tree)

    def _bind(self, target: ast.AST, value: ast.AST) -> None:
        """Binds each name in target to value; a tuple target and a tuple value of one length bind pairwise."""
        if isinstance(target, SEQUENCES) and isinstance(value, SEQUENCES) and len(target.elts) == len(value.elts):
            for part, part_value in zip(target.elts, value.elts):
                self._bind(part, part_value)
            return
        for node in ast.walk(target):
            if isinstance(node, ast.Name):
                self.bindings.setdefault(node.id, []).append(value)

    def _bind_parameters(self, tree: ast.AST) -> None:
        """Binds each parameter of a function the code defines to the arguments of the code's calls of it (by position
        and by keyword), and its default; a parameter with neither stays unknown."""
        functions = {node.name: node for node in ast.walk(tree) if isinstance(node, FUNCTIONS)}
        for node in ast.walk(tree):
            if not (isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in functions):
                continue
            params = functions[node.func.id].args
            names = [a.arg for a in params.posonlyargs + params.args]
            for name, value in zip(names, node.args):
                self.bindings.setdefault(name, []).append(value)
            for keyword in node.keywords:
                if keyword.arg is not None:
                    self.bindings.setdefault(keyword.arg, []).append(keyword.value)
        for function in functions.values():
            params = function.args
            positional = params.posonlyargs + params.args
            for param, default in zip(positional[len(positional) - len(params.defaults):], params.defaults):
                self.bindings.setdefault(param.arg, []).append(default)

    def dotted(self, func: ast.AST) -> str | None:
        """`os.path.join` for a call through a module (an import's local name resolved), `open` for a builtin."""
        parts = []
        while isinstance(func, ast.Attribute):
            parts.append(func.attr)
            func = func.value
        if not isinstance(func, ast.Name):
            return None
        if func.id in self.modules:
            return ".".join([self.modules[func.id], *reversed(parts)])
        return None if parts or func.id in self.bindings else func.id

    def _rooted_at_module(self, node: ast.AST) -> bool:
        while isinstance(node, (ast.Attribute, ast.Subscript)):
            node = node.value
        return isinstance(node, ast.Name) and node.id in self.modules and node.id not in self.bindings

    def value(self, node: ast.AST, depth: int = 0, seen: frozenset = frozenset()) -> tuple[list[str], bool]:
        """(the string constants node is built from, whether part of it is unknown)."""
        if isinstance(node, ast.Constant):
            return ([node.value] if isinstance(node.value, str) else []), False
        if isinstance(node, ast.Name):
            if node.id in self.modules and node.id not in self.bindings:
                return [], False
            if node.id in seen:
                return [], False
            if node.id not in self.bindings or depth >= MAX_DEPTH:
                return [], True
            return self._join([self.value(v, depth + 1, seen | {node.id}) for v in self.bindings[node.id]])
        if isinstance(node, ast.Call):
            parts = [self.value(a, depth, seen) for a in node.args]
            parts += [self.value(k.value, depth, seen) for k in node.keywords]
            if isinstance(node.func, ast.Attribute) and not self._rooted_at_module(node.func.value):
                parts.append(self.value(node.func.value, depth, seen))  # a method's receiver: p.with_suffix(...)
            return self._join(parts)
        if isinstance(node, (ast.Attribute, ast.Subscript)) and self._rooted_at_module(node):
            return [], True  # data from a module: sys.argv[1], os.environ["X"]
        return self._join([self.value(child, depth, seen) for child in ast.iter_child_nodes(node)])

    @staticmethod
    def _join(parts: list[tuple[list[str], bool]]) -> tuple[list[str], bool]:
        return [t for texts, _ in parts for t in texts], any(unknown for _, unknown in parts)

    def target(self, node: ast.AST, deleting: bool = False) -> Target:
        texts, unknown = self.value(node)
        return Target(texts, unknown, deleting)


def _mode_writes(code: _Code, mode: ast.AST | None) -> bool:
    if mode is None:
        return False
    texts, unknown = code.value(mode)
    return unknown or any(WRITE_MODE & set(t) for t in texts)


def _keyword(call: ast.Call, names: tuple[str, ...]) -> ast.AST | None:
    return next((k.value for k in call.keywords if k.arg in names), None)


def _arg(call: ast.Call, index: int, names: tuple[str, ...] = ()) -> ast.AST | None:
    return call.args[index] if len(call.args) > index else _keyword(call, names)


def _call_targets(code: _Code, call: ast.Call) -> list[Target]:
    name = code.dotted(call.func)
    out = []
    if name in OPEN_FUNCS:
        path = _arg(call, 0, ("file",))
        if path is not None and _mode_writes(code, _arg(call, 1, (MODE_KEY,))):
            out.append(code.target(path))
    elif name == OS_OPEN:
        path, flags = _arg(call, 0, ("path",)), _arg(call, 1, ("flags",))
        if path is not None and flags is not None and any(
                isinstance(n, ast.Attribute) and n.attr in OPEN_FLAGS for n in ast.walk(flags)):
            out.append(code.target(path))
    elif name in FUNC_COPIES or name in FUNC_MOVES:
        dest = _arg(call, 1, DEST_KEYS)
        if dest is not None:
            out.append(code.target(dest))
        if name in FUNC_MOVES and (src := _arg(call, 0, ("src",))) is not None:
            out.append(code.target(src, deleting=True))
    elif name in FUNC_WRITES or name in FUNC_DELETES:
        if (path := _arg(call, 0, ("path",))) is not None:
            out.append(code.target(path, deleting=name in FUNC_DELETES))
    elif name is None and isinstance(call.func, ast.Attribute):
        method, receiver = call.func.attr, call.func.value
        if method in METHOD_WRITES:
            out.append(code.target(receiver))
        elif method in METHOD_DELETES:
            out.append(code.target(receiver, deleting=True))
        elif method in METHOD_MOVES and len(call.args) + len(call.keywords) == 1:
            out.append(code.target(call.args[0] if call.args else call.keywords[0].value))
            out.append(code.target(receiver, deleting=True))
        elif method == METHOD_OPEN and _mode_writes(code, _arg(call, 0, (MODE_KEY,))):
            out.append(code.target(receiver))
    return out


def python_targets(code_text: str) -> list[Target] | None:
    """Every write and delete target of the code (see the module docstring), or None when it isn't Python."""
    try:
        tree = ast.parse(code_text)
    except (SyntaxError, ValueError):
        return None
    code = _Code(tree)
    return [t for node in ast.walk(tree) if isinstance(node, ast.Call) for t in _call_targets(code, node)]
