from __future__ import annotations
import itertools
import math
import random
import unittest
from psc.clock import BeatMap, Transport, Event, EventCursor, keyed_u32, keyed_unit
from psc.geometry import direction, inverse_aim, dot, unit, reflect, ray_aabb, ellipse_targets, ring_phases
from psc.assignment import hungarian, solve_optional
from psc.motion import AxisTransition, minimum_duration, sinusoid_period, smooth5
from psc.patterns import orbit, figure_eight, traveling_wave, pulse, laser_fan, halo_lobe, smooth_noise
from psc.atmosphere import density_at, preparation_source, mix_zones, optical_visibility, particle_position
from psc.planner import Scene, plan_scenes
from psc.budget import Bundle, allocate, flash_schedule
from psc.compositor import Layer, compose_scalar
from psc.audio import fft, robust_normalize, frame_features, correlation_offset


class ClockTests(unittest.TestCase):
    def test_variable_tempo_roundtrip(self):
        b = BeatMap((0, .5, 1.1, 1.8, 2.2), 8)
        for i in range(221):
            self.assertAlmostEqual(b.time_at(b.beat_at(i / 100)), i / 100)

    def test_beat_clamping(self):
        b = BeatMap((1, 2), 4)
        self.assertEqual(b.beat_at(-10), 4)
        self.assertEqual(b.time_at(20), 2)

    def test_bad_beats(self):
        for times in ((0,), (0, 0), (1, 0), (0, math.nan)):
            with self.assertRaises(ValueError):
                BeatMap(times)

    def test_transport(self):
        self.assertEqual(Transport(1, 2, 100, 20, 2).position(103), 26)
        self.assertEqual(Transport(1, 2, 100, 20, 2, True).position(103), 20)

    def test_events_once(self):
        c = EventCursor([Event("a", 1), Event("b", 2)])
        c.reset(1, 0)
        self.assertEqual([e.id for e in c.advance(1, 1.02)], ["a"])
        self.assertEqual(c.advance(1, 1.02), [])

    def test_join_no_replay(self):
        self.assertEqual(EventCursor([Event("a", 1)]).advance(1, 1.01), [])

    def test_seek_no_replay(self):
        c = EventCursor([Event("a", 1)])
        c.reset(1, 0)
        self.assertEqual(c.advance(1, 1.01, True), [])

    def test_late_event_suppressed(self):
        c = EventCursor([Event("a", 1, .1)])
        c.reset(1, 0)
        self.assertEqual(c.advance(1, 1.5), [])

    def test_epoch_replay(self):
        c = EventCursor([Event("a", 1)])
        for epoch in (1, 2):
            c.reset(epoch, 0)
            self.assertEqual(len(c.advance(epoch, 1)), 1)

    def test_time_zero(self):
        c = EventCursor([Event("a", 0)])
        c.reset(1, -1e-6)
        self.assertEqual(len(c.advance(1, 0)), 1)

    def test_pause_not_duplicate(self):
        c = EventCursor([Event("a", 1)])
        c.reset(1, 0)
        c.advance(1, 1)
        for _ in range(100):
            self.assertEqual(c.advance(1, 1), [])

    def test_hash_field_boundaries(self):
        self.assertNotEqual(keyed_u32("a", "bc"), keyed_u32("ab", "c"))
        self.assertEqual(keyed_u32("a", 1), keyed_u32("a", "1"))

    def test_hash_range(self):
        for i in range(1000):
            self.assertTrue(0 <= keyed_unit("fixture", i) < 1)


class GeometryTests(unittest.TestCase):
    def test_inverse_forward_random(self):
        rng = random.Random(42)
        for _ in range(500):
            p, t = rng.uniform(-4, 4), rng.uniform(-1.5, 1.5)
            d = direction(p, t)
            q = inverse_aim(d, (0, 0), (-3 * math.pi, 3 * math.pi), (-math.pi, math.pi))
            self.assertIsNotNone(q)
            self.assertAlmostEqual(dot(direction(*q), d), 1, places=10)

    def test_vertical_pan_preserved(self):
        q = inverse_aim((0, 1, 0), (1.2, 0), (-2, 2), (-2, 2))
        self.assertAlmostEqual(q[0], 1.2)

    def test_unreachable(self):
        self.assertIsNone(inverse_aim((1, 0, 0), (0, 0), (-.1, .1), (-.1, .1)))

    def test_nearest_wrap(self):
        q = inverse_aim(direction(-3.1, 0), (3.1, 0), (-7, 7), (-1, 1))
        self.assertLess(abs(q[0] - 3.1), .1)

    def test_reflection(self):
        self.assertEqual(reflect((2, 3, 4), (0, 0, 0), (1, 0, 0)), (-2, 3, 4))

    def test_zero_direction(self):
        with self.assertRaises(ValueError):
            unit((0, 0, 0))

    def test_ray_hit(self):
        self.assertEqual(ray_aabb((0, 0, 0), (1, 0, 0), (2, -1, -1), (4, 1, 1), 10), 2)

    def test_ray_miss_parallel(self):
        self.assertIsNone(ray_aabb((0, 2, 0), (1, 0, 0), (2, -1, -1), (4, 1, 1), 10))

    def test_ray_inside(self):
        self.assertEqual(ray_aabb((0, 0, 0), (1, 0, 0), (-1, -1, -1), (1, 1, 1), 10), 1)

    def test_ray_range(self):
        self.assertIsNone(ray_aabb((0, 0, 0), (1, 0, 0), (2, -1, -1), (4, 1, 1), 1))

    def test_ellipse_cardinality(self):
        for n in (0, 1, 7, 12, 101):
            self.assertEqual(len(ellipse_targets(n, 10, 5)), n)

    def test_ellipse_equal_arc(self):
        points = ellipse_targets(200, 10, 5)
        distances = [math.dist(points[i], points[(i + 1) % 200]) for i in range(200)]
        self.assertLess(max(distances) / min(distances), 1.01)

    def test_phase_does_not_need_neighbors(self):
        points = [(1, 0, 0), (0, 0, 1), (-1, 0, 0)]
        self.assertEqual(ring_phases(points)[1], ring_phases([points[1]])[0])


class AssignmentTests(unittest.TestCase):
    def test_known_assignment(self):
        self.assertEqual(hungarian([[4, 1, 3], [2, 0, 5], [3, 2, 2]]), [1, 0, 2])

    def test_random_vs_exhaustive(self):
        rng = random.Random(9)
        for n in range(1, 5):
            for _ in range(30):
                m = n + 1
                cost = [[rng.randrange(20) for _ in range(m)] for _ in range(n)]
                actual = sum(cost[i][j] for i, j in enumerate(hungarian(cost)))
                expected = min(sum(cost[i][j] for i, j in enumerate(p)) for p in itertools.permutations(range(m), n))
                self.assertEqual(actual, expected)

    def test_unassigned_allowed(self):
        self.assertEqual(solve_optional([[None], [1]], 10), [None, 0])

    def test_empty(self):
        self.assertEqual(hungarian([]), [])
        self.assertEqual(solve_optional([[], []], 1), [None, None])

    def test_prefer_idle_to_expensive(self):
        self.assertEqual(solve_optional([[20]], 10), [None])

    def test_ragged_rejected(self):
        with self.assertRaises(ValueError):
            hungarian([[1, 2], [1]])


class MotionTests(unittest.TestCase):
    def test_quintic_endpoints(self):
        t = AxisTransition(1, 4, 10, 2)
        self.assertEqual(t.sample(10)[:3], (1, 0, 0))
        self.assertEqual(t.sample(12)[:3], (4, 0, 0))

    def test_quintic_bounds(self):
        for d in (.01, 1, 4, -7):
            duration = minimum_duration(d, 2, 3, 20)
            t = AxisTransition(0, d, 0, duration)
            for i in range(1001):
                _, v, a, j = t.sample(duration * i / 1000)
                self.assertLessEqual(abs(v), 2 + 1e-9)
                self.assertLessEqual(abs(a), 3 + 1e-9)
                self.assertLessEqual(abs(j), 20 + 1e-9)

    def test_sinusoidal_limits(self):
        t = sinusoid_period(.8, 1, 2, 8)
        self.assertLessEqual(.8 * 2 * math.pi / t, 1 + 1e-10)
        self.assertLessEqual(.8 * (2 * math.pi / t) ** 2, 2 + 1e-10)

    def test_transition_seekable(self):
        t = AxisTransition(0, 2, 0, 10)
        order = [9, 2, 5, 0, 10]
        self.assertEqual([t.sample(x) for x in order], [t.sample(x) for x in order])

    def test_zero_travel(self):
        self.assertEqual(minimum_duration(0, 1, 1), 0)
        self.assertEqual(AxisTransition(2, 2, 0, 0).sample(1), (2, 0, 0, 0))

    def test_instant_travel_rejected(self):
        with self.assertRaises(ValueError):
            AxisTransition(0, 1, 0, 0)


class PatternTests(unittest.TestCase):
    def test_orbit_period(self):
        for x, y in zip(orbit((0, 0, 0), (2, 3), .2), orbit((0, 0, 0), (2, 3), 1.2)):
            self.assertAlmostEqual(x, y)

    def test_eight_center(self):
        self.assertEqual(figure_eight((0, 0, 0), (2, 3), 0), (0, 0, 0))

    def test_wave_phase(self):
        self.assertAlmostEqual(traveling_wave(.25, 1, 4), 0)

    def test_pulse_bounds(self):
        for i in range(1000):
            self.assertTrue(.2 <= pulse(i / 100, 1, .4, base=.2, peak=.8) <= .8)

    def test_single_laser_ray(self):
        self.assertEqual(laser_fan(1, 2, .1, .2), [(.1, .2)])
        self.assertEqual(laser_fan(0, 2, .1, .2), [])

    def test_heterogeneous_lasers(self):
        for count in (3, 7, 32, 65):
            rays = laser_fan(count, 1, 0, .1)
            self.assertEqual(len(rays), count)
            self.assertAlmostEqual(rays[0][0], -rays[-1][0])

    def test_halo_wrap(self):
        self.assertAlmostEqual(halo_lobe(.99, .01, .1), halo_lobe(.01, .99, .1))

    def test_noise_seekable(self):
        a = smooth_noise("head-7", 13.6, 2)
        smooth_noise("head-7", 55, 2)
        self.assertEqual(a, smooth_noise("head-7", 13.6, 2))


class AtmosphereTests(unittest.TestCase):
    def test_density_equilibrium(self):
        self.assertAlmostEqual(density_at(2, .4, .2, 100), 2)

    def test_density_segment_composition(self):
        self.assertAlmostEqual(density_at(density_at(.1, .2, .3, 2), .2, .3, 4), density_at(.1, .2, .3, 6))

    def test_no_loss(self):
        self.assertEqual(density_at(1, .5, 0, 2), 2)

    def test_preparation(self):
        source = preparation_source(.1, .7, .1, 10, 1)
        self.assertAlmostEqual(density_at(.1, source, .1, 10), .7)

    def test_preparation_cap(self):
        self.assertEqual(preparation_source(0, 1, .1, .1, .01), .01)

    def test_mixing_mass_conserved(self):
        initial, volume = [1., 0., .2], [1., 3., 2.]
        result = mix_zones(initial, volume, [0]*3, [0]*3, [(0, 1, 2), (1, 2, 3)], 10)
        self.assertAlmostEqual(sum(a*b for a,b in zip(initial,volume)), sum(a*b for a,b in zip(result,volume)))
        self.assertTrue(all(x >= 0 for x in result))

    def test_mixing_equilibrium(self):
        result = mix_zones([.5, .5], [1, 2], [0, 0], [0, 0], [(0, 1, 3)], 30)
        self.assertAlmostEqual(result[0], .5)
        self.assertAlmostEqual(result[1], .5)

    def test_optical_bounds(self):
        self.assertEqual(optical_visibility(0, 20, 1), 0)
        self.assertTrue(0 < optical_visibility(.1, 20, 1) < 1)

    def test_ballistic(self):
        self.assertEqual(particle_position((0,0,0), (1,2,0), (0,-10,0), 0, 1), (1,-3,0))

    def test_drag_damps(self):
        x = particle_position((0,0,0), (10,0,0), (0,0,0), 1, 1)[0]
        self.assertTrue(0 < x < 10)


class PlannerBudgetTests(unittest.TestCase):
    def test_scene_sequence(self):
        scenes = [Scene("soft", .2, .9), Scene("hard", .9, .1)]
        result, _ = plan_scenes([{"energy":.2,"fluidity":.9}, {"energy":.9,"fluidity":.1}], scenes)
        self.assertEqual(result, ["soft", "hard"])

    def test_rare_budget(self):
        result, _ = plan_scenes([{"energy":1,"fluidity":0}]*6,
            [Scene("rare",1,0,True),Scene("normal",.9,.1)], rare_budget=1, max_repeat=10)
        self.assertEqual(result.count("rare"), 1)

    def test_forbidden_transition(self):
        result, _ = plan_scenes([{"energy":0},{"energy":1}], [Scene("a",0,.5),Scene("b",1,.5)], {("a","b"):None})
        self.assertNotEqual(result, ["a","b"])

    def test_impossible_plan(self):
        with self.assertRaises(ValueError):
            plan_scenes([{},{}], [Scene("a",.5,.5)], max_repeat=1)

    def test_bundle_not_split(self):
        items = [Bundle("pair", 3, {"beams":2}, ("a","b")), Bundle("single",1,{"beams":1},("c",))]
        self.assertEqual([b.id for b in allocate(items,{"beams":1})], ["single"])

    def test_multi_resource(self):
        items = [Bundle("a",4,{"beams":2,"lights":1}), Bundle("b",3,{"beams":2,"lights":1})]
        result = allocate(items, {"beams":4,"lights":1})
        self.assertEqual(len(result), 1)

    def test_unknown_resource(self):
        with self.assertRaises(ValueError):
            allocate([Bundle("a",1,{"unknown":1})],{"beams":1})

    def test_aggregate_flash_window(self):
        result = flash_schedule([i * .05 for i in range(100)])
        for t in result:
            self.assertLessEqual(sum(t-1+1e-10 < x <= t for x in result),3)

    def test_simultaneous_flash_cluster(self):
        self.assertEqual(flash_schedule([0,0,0]),[0])

    def test_hard_cap_survives_override(self):
        self.assertEqual(compose_scalar(.3, [Layer("staff",10,"replace",1)], accessibility_max=.2), .2)

    def test_caps_survive_later_replacement(self):
        self.assertEqual(compose_scalar(.3,[Layer("blackout",5,"cap",0),Layer("staff",10,"replace",1)]), 0)

    def test_composition_order(self):
        self.assertAlmostEqual(compose_scalar(.2,[Layer("a",1,"add",.2),Layer("b",2,"multiply",2)]), .8)


class AudioTests(unittest.TestCase):
    def test_fft_vs_dft(self):
        samples = [1,2,4,5,0,3,1,0]
        expected = [sum(x * complex(math.cos(-2*math.pi*k*j/8),math.sin(-2*math.pi*k*j/8)) for j,x in enumerate(samples)) for k in range(8)]
        for a,b in zip(fft(samples),expected):
            self.assertAlmostEqual(abs(a-b),0,places=10)

    def test_fft_invalid(self):
        with self.assertRaises(ValueError):
            fft([1,2,3])

    def test_silence(self):
        f = frame_features([0]*256, 8000)
        self.assertEqual(f["rms"],0)
        self.assertEqual(f["centroid_hz"],0)
        self.assertEqual(robust_normalize([0]*20),[0]*20)

    def test_frequency_centroid(self):
        samples = [math.sin(2*math.pi*1000*i/8000) for i in range(1024)]
        self.assertAlmostEqual(frame_features(samples,8000)["centroid_hz"],1000,delta=2)

    def test_flux_no_change(self):
        x = [math.sin(i) for i in range(256)]
        a = frame_features(x,8000)
        self.assertEqual(frame_features(x,8000,a["magnitudes"])["positive_log_flux"],0)

    def test_alignment(self):
        rng = random.Random(2)
        x = [rng.random() for _ in range(100)]
        lag, score = correlation_offset(x,[0]*7 + x,15)
        self.assertEqual(lag,7)
        self.assertAlmostEqual(score,1)

    def test_constant_alignment_rejected(self):
        with self.assertRaises(ValueError):
            correlation_offset([0]*10,[0]*10,2)


if __name__ == '__main__':
    unittest.main()
