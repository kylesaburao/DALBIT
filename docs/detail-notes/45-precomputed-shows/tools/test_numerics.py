#!/usr/bin/env python3
"""Scene-numerics freshness/shape tests; run with the exporter test discovery command."""
from contextlib import redirect_stdout
import importlib.util
import io
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('generate_numerics',Path(__file__).with_name('generate_numerics.py'))
NUMERICS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(NUMERICS)


class NumericalPackageTests(unittest.TestCase):
    def fixture(self):
        key='StadiumBigRoomHouseD'
        coverage=[{'venueId':'hanmadang','keys':[key],'kind':'scene-numerics','schemaVersion':1,'inputVersion':1,
                   'tracks':{key:{'duration':10,'analysisRevision':2,'scenes':['hold']}}}]
        data={'kind':'scene-numerics','schemaVersion':1,'inputVersion':1,'venueId':'hanmadang','trackKey':key,
              'duration':10,'analysisRevision':2,'scenes':{'hold':{'hold':True}}}
        return coverage,[{'data':data}]

    def test_exact_stage_inventory_and_contract_identity(self):
        coverage,prepared=self.fixture()
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            with patch.object(NUMERICS,'OUTPUT',root/'data'),patch.object(NUMERICS,'MANIFEST',root/'manifest.json'),patch.object(NUMERICS,'dependency_state',return_value=({'compiler':'hash'},'digest')),patch.object(NUMERICS.export,'run_compiler',return_value=(coverage,[])):
                NUMERICS.write_package(coverage,prepared,True)
                original=NUMERICS.MANIFEST.read_bytes()
                first_bytes={path.name:path.read_bytes() for path in NUMERICS.OUTPUT.iterdir()}
                NUMERICS.write_package(coverage,prepared,True)
                self.assertEqual(original,NUMERICS.MANIFEST.read_bytes())
                self.assertEqual(first_bytes,{path.name:path.read_bytes() for path in NUMERICS.OUTPUT.iterdir()})
                NUMERICS.check_package(True)
                with self.assertRaisesRegex(ValueError,'first-song'):
                    NUMERICS.check_package(False)
                missing=json.loads(original)
                missing['tracks'][0]['scenes']=[]
                NUMERICS.MANIFEST.write_text(json.dumps(missing))
                with self.assertRaisesRegex(ValueError,'scene-stage'):
                    NUMERICS.check_package(True)
                wrong=json.loads(original)
                wrong['tracks'][0]['kind']='complete-track'
                NUMERICS.MANIFEST.write_text(json.dumps(wrong))
                with self.assertRaisesRegex(ValueError,'version'):
                    NUMERICS.check_package(True)
                NUMERICS.MANIFEST.write_bytes(original)
                with patch.object(NUMERICS,'dependency_state',return_value=({'Kit':'changed'},'changed')):
                    with self.assertRaisesRegex(ValueError,'stale numerical'):
                        NUMERICS.check_package(True)
                with patch.object(NUMERICS,'dependency_state',return_value=({'studio/club/client/Show/OrbitFamily.luau':'changed'},'changed')):
                    with self.assertRaisesRegex(ValueError,'full regeneration required'):
                        NUMERICS.reflow_saved()
                extra=NUMERICS.OUTPUT/'Unlisted.luau' 
                extra.write_text('return {}\n')
                with self.assertRaisesRegex(ValueError,'inventory mismatch'):
                    NUMERICS.check_package(True)
                with self.assertRaisesRegex(ValueError,'inventory mismatch'):
                    NUMERICS.write_package(coverage,prepared,True)
                extra.unlink()
                payload=NUMERICS.OUTPUT/'HanmadangStadiumBigRoomHouseD.luau' 
                payload.write_text('return {}\n')
                with self.assertRaisesRegex(ValueError,'modified numerical'):
                    NUMERICS.check_package(True)

    def test_missing_key_and_wrong_analysis_rejected(self):
        coverage,prepared=self.fixture()
        key='StadiumBigRoomHouseD'
        tracks=[{'kind':'scene-numerics','schemaVersion':1,'inputVersion':1,'venueId':'hanmadang','trackKey':key,
                 'duration':10,'analysisRevision':2,'scenes':['hold']}]
        with self.assertRaisesRegex(ValueError,'keys'):
            NUMERICS.validate(coverage,[],True)
        tracks[0]['analysisRevision']=3
        with self.assertRaisesRegex(ValueError,'analysisRevision'):
            NUMERICS.validate(coverage,tracks,True)


class KitReadsLuauTests(unittest.TestCase):
    """KitReads.luau on a small Kit, in a temp folder beside its driver."""

    PRELUDE = '''
local KitReads = require("./KitReads")
local function fresh()
    local stand, frozen = KitReads.deferFreeze()
    local shared = stand.freeze({ size = 2, unread = 3 })
    local kit = {
        A = { shared = shared, alpha = 1, beta = 2, gamma = 3, delta = 4, eps = 5, zeta = 6 },
        B = { shared = shared },
        List = { "x", "y" },
        Frozen = stand.freeze({ held = 1, other = 2 }),
        Plan = { z = 1 },
    }
    return kit, kit.Plan, frozen
end
'''

    def run_driver(self,body):
        with tempfile.TemporaryDirectory(prefix='kitreads-test-') as temp:
            shutil.copy(NUMERICS.KIT_READS_TRACER,temp)
            driver=Path(temp)/'driver.luau'
            driver.write_text(self.PRELUDE+body)
            return subprocess.run(['luau',str(driver)],capture_output=True,text=True)

    def test_traced_iteration_keeps_next_order(self):
        # Catches a shadow whose order differs from the real table's: generated bytes would change under the trace.
        result=self.run_driver('''
local plain = fresh()
local kit, plan, frozen = fresh()
KitReads.trace(kit, plan, frozen)
local a, b = {}, {}
for key in next, plain.A do table.insert(a, key) end
for key in kit.A do table.insert(b, key) end
assert(table.concat(a, ",") == table.concat(b, ","), table.concat(a, ",") .. " vs " .. table.concat(b, ","))
print("SAME")
''')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn('SAME',result.stdout)

    def test_raw_pairs_on_a_traced_table_errors(self):
        # Catches raw access silently seeing an empty table, which would make the recorded reads incomplete.
        result=self.run_driver('''
local kit, plan, frozen = fresh()
KitReads.trace(kit, plan, frozen)
for key, value in pairs(kit.A) do
    local _ = value.anything
end
print("UNCAUGHT")
''')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('UNCAUGHT',result.stdout)
        self.assertIn('raw access of a traced Kit table',result.stdout+result.stderr)

    def test_alias_read_records_every_route(self):
        # Catches a shared table recorded under one route: an edit that un-shares it would then pass --check.
        result=self.run_driver('''
local kit, plan, frozen = fresh()
local trace = KitReads.trace(kit, plan, frozen)
local _ = kit.A.shared.size
print(table.concat(trace.paths(), " "))
''')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        paths=result.stdout.split()
        for path in ('Kit.A.shared.size','Kit.B.shared.size','Kit.A.shared','Kit.A','Kit'):
            self.assertIn(path,paths)
        self.assertNotIn('Kit.A.shared.unread',paths)
        self.assertNotIn('Kit.A.alpha',paths)

    def test_frozen_table_stays_frozen_and_traces_by_field(self):
        # Catches the deferred freeze being lost (the compiler would see a writable table) or a frozen table being read whole.
        result=self.run_driver('''
local kit, plan, frozen = fresh()
local trace = KitReads.trace(kit, plan, frozen)
assert(table.isfrozen(kit.Frozen))
local _ = kit.Frozen.held
assert(not pcall(function() kit.Frozen.held = 9 end))
print(table.concat(trace.paths(), " "))
''')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn('Kit.Frozen.held',result.stdout.split())
        self.assertNotIn('Kit.Frozen.other',result.stdout.split())

    def test_clone_write_stays_on_the_clone(self):
        # Catches VenueHeadLimits.kit's clone-then-write of a Kit table failing, or reaching the original.
        result=self.run_driver('''
local kit, plan, frozen = fresh()
KitReads.trace(kit, plan, frozen)
local copy = table.clone(kit.Frozen)
copy.held = 7
assert(copy.held == 7 and copy.other == 2 and kit.Frozen.held == 1)
assert(not pcall(function() for _ in copy do end end), "iterating a written clone must be loud")
assert(not pcall(function() kit.A.alpha = 9 end), "writing a Kit table must be loud")
print("SAME")
''')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_evaluate_names_each_difference(self):
        # Catches a missing path, a changed type or an added key reading the same as before.
        result=self.run_driver('''
local kit, plan = fresh()
kit.Gone = nil
kit.Fn = function() end
for _, row in KitReads.evaluate(kit, plan, { "Kit", "Kit.A#keys", "Kit.A.alpha", "Kit.Gone", "Kit.List", "Kit.Plan", "Kit.Fn" }) do
    print(row.path, row.value, table.concat(row.functions, ","))
end
''')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        rows={line.split('\t')[0]:line.split('\t')[1:] for line in result.stdout.splitlines()}
        self.assertEqual(rows['Kit'][0],'table')
        self.assertEqual(rows['Kit.A.alpha'][0],'1')
        self.assertEqual(rows['Kit.Gone'][0],'nil')
        self.assertIn('s1:x',rows['Kit.List'][0])
        self.assertEqual(rows['Kit.Fn'],['fn','Kit.Fn'])
        self.assertIn('s5:alpha',rows['Kit.A#keys'][0])

    def test_prune_removes_only_unread_keys(self):
        # Catches a prune that keeps everything, which would make --verify-reads prove nothing.
        result=self.run_driver('''
local kit, plan, frozen = fresh()
local removed = KitReads.prune(kit, plan, frozen, { "Kit.A", "Kit.A.alpha", "Kit.Frozen", "Kit.Frozen.held" })
assert(kit.A.alpha == 1 and kit.A.beta == nil and kit.B == nil and kit.Frozen.other == nil and table.isfrozen(kit.Frozen))
print("REMOVED", removed)
''')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn('REMOVED',result.stdout)


KIT_TEXT = '''local Plan = require(script.Parent.Plan)
local Kit = {}
-- a comment that must not count
local unrelated = 1
local scale = 2
local doubled = scale * 2
local rate = 5
rate = rate + 1
local fromKit = 3
function Kit.pick(x)
\t-- a body comment
\treturn x * doubled + Plan.W
end
function Kit.rated(x)
\treturn x * rate
end
Kit.Base = 7
local derived = Kit.Base * 2
function Kit.leans(x)
\treturn x + derived
end
return Kit
'''


class KitReadsSourceTests(unittest.TestCase):
    def closure(self,text,path):
        return ' '.join(NUMERICS.kit_reads.function_closure(text,path))

    def test_function_read_pulls_its_top_level_locals(self):
        # Catches an edit to a local a read function uses passing --check: it must change the function's text.
        closure=self.closure(KIT_TEXT,'Kit.pick')
        self.assertIn('local doubled = scale * 2',closure)
        self.assertIn('local scale = 2',closure)
        self.assertNotIn('unrelated',closure)
        self.assertNotEqual(closure,self.closure(KIT_TEXT.replace('local scale = 2','local scale = 3'),'Kit.pick'))

    def test_later_write_to_a_local_is_in_the_closure(self):
        # Catches a top-level reassignment being missed because only the local's declaration was read.
        self.assertNotEqual(self.closure(KIT_TEXT,'Kit.rated'),self.closure(KIT_TEXT.replace('rate = rate + 1','rate = rate + 2'),'Kit.rated'))

    def test_comment_edit_leaves_the_closure_alone(self):
        # Catches a comment edit forcing regeneration through a read function's text.
        self.assertEqual(self.closure(KIT_TEXT,'Kit.pick'),self.closure(KIT_TEXT.replace('a body comment','reworded'),'Kit.pick'))

    def test_local_computed_from_kit_falls_back_to_whole_text(self):
        # Catches a local computed from Kit fields hashing as text that doesn't show those fields' values.
        with self.assertRaises(NUMERICS.kit_reads.Unbounded):
            NUMERICS.kit_reads.function_closure(KIT_TEXT,'Kit.leans')
        whole=NUMERICS.kit_reads.function_text(KIT_TEXT,KIT_TEXT,'Kit.leans')
        self.assertEqual(whole,KIT_TEXT)

    def test_unknown_function_falls_back_to_whole_text(self):
        # Catches a function with no statement of its own hashing as nothing.
        self.assertEqual(NUMERICS.kit_reads.function_text(KIT_TEXT,KIT_TEXT,'Kit.Other.thing'),KIT_TEXT)

    def test_first_changed_read_names_the_path(self):
        # Catches --check's failure not naming the read that changed, including a read only one side has.
        self.assertIsNone(NUMERICS.first_changed_read({'a':'1'},{'a':'1'}))
        self.assertEqual(NUMERICS.first_changed_read({'a':'1','b':'2'},{'a':'1','b':'3'}),'b')
        self.assertEqual(NUMERICS.first_changed_read({'a':'1'},{'a':'1','c':'4'}),'c')

    def test_check_mode_notes_native_and_a_delivery_refuses_it(self):
        # Catches a delivery's --check --plain passing on numerics generated on native, or everyday --check failing on them.
        bundle=NUMERICS.export.luau_bundle
        for metadata in ({NUMERICS.LUAU_MODE_KEY:bundle.MODE_NATIVE},{}):
            with redirect_stdout(io.StringIO()) as out:
                NUMERICS.check_mode(metadata,False)
            self.assertIn('NOTE',out.getvalue())
            with self.assertRaisesRegex(ValueError,'--plain'):
                NUMERICS.check_mode(metadata,True)
        plain={NUMERICS.LUAU_MODE_KEY:bundle.MODE_PLAIN}
        with redirect_stdout(io.StringIO()) as out:
            NUMERICS.check_mode(plain,False)
            NUMERICS.check_mode(plain,True)
        self.assertEqual(out.getvalue(),'')


if __name__=='__main__':
    unittest.main()
