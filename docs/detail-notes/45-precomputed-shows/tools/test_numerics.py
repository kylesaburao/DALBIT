#!/usr/bin/env python3
"""Scene-numerics freshness/shape tests; run with the exporter test discovery command."""
import importlib.util
import json
from pathlib import Path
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


if __name__=='__main__':
    unittest.main()
