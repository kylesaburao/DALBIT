# Sourced by parity.sh and fixture.sh: python_gate_run <gate file> <args...> runs that Python gate read-only, its
# source fed on stdin (the hooks' route for reading the gate's file), as if it sat at studio/gates/tests/ of the
# current folder, so it measures this folder's tree with this folder's baseline. machine_lock is imported from the
# gate file's own studio/gates folder.
python_gate_run() {
  local source=${1:A}
  shift
  python3 -I -c '
import os, sys
gates, root = sys.argv[1], sys.argv[2]
fake = os.path.join(root, "studio", "gates", "tests", "code_quality_test.py")
sys.argv = [fake] + sys.argv[3:]
sys.path.append(gates)
code = compile(sys.stdin.read(), fake, "exec")
exec(code, {"__name__": "__main__", "__file__": fake})
' ${source:h:h} $PWD "$@" < $source
}
