--!strict
-- The accepted Lens car's recipes (brief 68 item 76): docs/detail-notes/68/sky-car-lens-recipes.json, the artifact's
-- source and the build's spec, returned verbatim as one string, which Build/SkyCar decodes at edit time
-- (HttpService:JSONDecode, a local parse). Never edited by hand: the test (studio/build/tests/sky_car.luau) fails unless
-- the string is that file byte for byte. A string because a .json module can't be typed: luau-lsp types each JSON
-- array by its first entry, so the recipes can't take their declared type without a cast through any.
-- ModuleScript at ServerStorage.DalbitBuild.SkyCarRecipes. Mirror of studio/build/SkyCarRecipes.luau.
return [[{
 "unions": [
  {
   "name": "BellyShell",
   "role": "The lacquer belly: hull, four thruster fairings that swell out of its flanks, cabin tub, door openings, nozzle sockets",
   "group": "Body",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "high",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      6,
      10.6,
      11
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21,
      10.6,
      11
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21,
      10.6,
      11
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      7.8,
      7.2,
      4.2
     ],
     "pos": [
      7.83,
      -2.3,
      3.4
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      9.2,
      7.6,
      3.4
     ],
     "pos": [
      6.8,
      -2.4,
      3.2
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      7.8,
      7.2,
      4.2
     ],
     "pos": [
      7.83,
      -2.3,
      -3.4
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      9.2,
      7.6,
      3.4
     ],
     "pos": [
      6.8,
      -2.4,
      -3.2
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      7.8,
      7.2,
      4.2
     ],
     "pos": [
      -7.83,
      -2.3,
      3.4
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      9.2,
      7.6,
      3.4
     ],
     "pos": [
      -6.8,
      -2.4,
      3.2
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      7.8,
      7.2,
      4.2
     ],
     "pos": [
      -7.83,
      -2.3,
      -3.4
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      9.2,
      7.6,
      3.4
     ],
     "pos": [
      -6.8,
      -2.4,
      -3.2
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      4.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -8.7,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      3.08,
      3.08,
      3.08
     ],
     "pos": [
      7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      3.08,
      3.08,
      3.08
     ],
     "pos": [
      7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      3.08,
      3.08,
      3.08
     ],
     "pos": [
      -7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      3.08,
      3.08,
      3.08
     ],
     "pos": [
      -7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      5.4,
      2.8,
      16
     ],
     "pos": [
      0,
      -0.6000000000000001,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "tool-add",
     "size": [
      6,
      10,
      10.4
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "tool-add",
     "size": [
      20.4,
      10,
      10.4
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "tool-add",
     "size": [
      20.4,
      10,
      10.4
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "tool-negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -6.6,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "DomeGlass",
   "role": "The glass dome each side of the doors",
   "group": "Dome",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "glass",
   "weight": "high",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21,
      6.6,
      11
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21,
      6.6,
      11
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.7,
      6.3,
      10.7
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.7,
      6.3,
      10.7
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      6,
      10,
      16
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      6,
      1.6
     ],
     "pos": [
      0,
      3,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "DomeSpine",
   "role": "The dome frame: a lacquer spine along the crest, tip to tip, carrying the door hinges",
   "group": "Dome",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "medium",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      6,
      6.64,
      11.04
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.04,
      6.64,
      11.04
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.04,
      6.64,
      11.04
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      6,
      6,
      10.4
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.4,
      6,
      10.4
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.4,
      6,
      10.4
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "DomeHoops",
   "role": "The dome frame: a hoop each side of the doors",
   "group": "Dome",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      0.2999999999999998,
      6.68,
      11.08
     ],
     "pos": [
      2.85,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      0.2999999999999998,
      6.68,
      11.08
     ],
     "pos": [
      -2.85,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      6.4,
      6,
      10.4
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "BeltLine",
   "role": "Brass line round the base of the dome",
   "group": "Brass lines",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "medium",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      6,
      10.66,
      11.06
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.06,
      10.66,
      11.06
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.06,
      10.66,
      11.06
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      6,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      4.54,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.54,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      5.4,
      12,
      16
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SillLine",
   "role": "Brass line along the shoulder at door-sill height, running into each fairing",
   "group": "Brass lines",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "medium",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      6,
      10.66,
      11.06
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.06,
      10.66,
      11.06
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.06,
      10.66,
      11.06
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      6,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      2.12,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.95,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      5.4,
      12,
      16
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SpineLines",
   "role": "Brass line along each edge of the spine",
   "group": "Brass lines",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "medium",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      6,
      6.68,
      11.08
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.08,
      6.68,
      11.08
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.08,
      6.68,
      11.08
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      6,
      6.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      6.5,
      10.9
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      6.5,
      10.9
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      1.46
     ],
     "pos": [
      0,
      3,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "RunningLightA",
   "role": "Small white running light round the tip",
   "group": "Lights and sensors",
   "palette": "LedWhite",
   "material": "Neon",
   "mat": "led",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.06,
      10.66,
      11.06
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      3.7199999999999998,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -4.38,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      12,
      16
     ],
     "pos": [
      -2.5,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SensorWindowA",
   "role": "Flush dark sensor pane under the running light",
   "group": "Lights and sensors",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "sensor",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.04,
      10.639999999999999,
      11.04
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      3.2199999999999998,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.12,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4.9
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4.9
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      12,
      16
     ],
     "pos": [
      -2.5,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "RunningLightB",
   "role": "Small white running light round the tip",
   "group": "Lights and sensors",
   "palette": "LedWhite",
   "material": "Neon",
   "mat": "led",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.06,
      10.66,
      11.06
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      3.7199999999999998,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -4.38,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      12,
      16
     ],
     "pos": [
      2.5,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SensorWindowB",
   "role": "Flush dark sensor pane under the running light",
   "group": "Lights and sensors",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "sensor",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      21.04,
      10.639999999999999,
      11.04
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      20.9,
      10.5,
      10.9
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      3.2199999999999998,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.12,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4.9
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4.9
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      12,
      16
     ],
     "pos": [
      2.5,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "Door1.Panel",
   "role": "Door lower panel",
   "group": "Doors",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      10.6,
      11
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      10,
      10.4
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      4.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.98,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door1"
  },
  {
   "name": "Door1.Glass",
   "role": "Door glass, from the belt to the spine",
   "group": "Doors",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "glass",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      6.6,
      11
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      6.3,
      10.7
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -3.2
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door1"
  },
  {
   "name": "Door1.BeltLine",
   "role": "The belt line across the door",
   "group": "Doors",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      10.66,
      11.06
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      4.54,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.54,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door1"
  },
  {
   "name": "Door1.SillLine",
   "role": "The sill line across the door",
   "group": "Doors",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      10.66,
      11.06
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      2.12,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.95,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door1"
  },
  {
   "name": "Door1.Pad",
   "role": "Touch pad that opens the door",
   "group": "Doors",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "sensor",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      1.4,
      10.68,
      11.08
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      1.6,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      3.2,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      -4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door1"
  },
  {
   "name": "Door2.Panel",
   "role": "Door lower panel",
   "group": "Doors",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      10.6,
      11
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      10,
      10.4
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      4.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.98,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door2"
  },
  {
   "name": "Door2.Glass",
   "role": "Door glass, from the belt to the spine",
   "group": "Doors",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "glass",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      6.6,
      11
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      6.3,
      10.7
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      3.2
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door2"
  },
  {
   "name": "Door2.BeltLine",
   "role": "The belt line across the door",
   "group": "Doors",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      10.66,
      11.06
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      4.54,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -3.54,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door2"
  },
  {
   "name": "Door2.SillLine",
   "role": "The sill line across the door",
   "group": "Doors",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      5.32,
      10.66,
      11.06
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      5.5200000000000005,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      2.12,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5.95,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door2"
  },
  {
   "name": "Door2.Pad",
   "role": "Touch pad that opens the door",
   "group": "Doors",
   "palette": "EclipseGlass",
   "material": "Glass",
   "mat": "sensor",
   "weight": "low",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      1.4,
      10.68,
      11.08
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      1.6,
      10.5,
      10.9
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      3.2,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -5,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      20,
      8
     ],
     "pos": [
      0,
      0,
      4
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "door2"
  },
  {
   "name": "PodAR.Nozzle",
   "role": "Swivelling thruster nozzle with its bore",
   "group": "Thruster pods",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3,
      3,
      3
     ],
     "pos": [
      7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      1.4,
      2.2,
      2.2
     ],
     "pos": [
      7.83,
      -5.1000000000000005,
      3.3
     ],
     "rot": [
      0,
      0,
      90
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      1,
      4
     ],
     "pos": [
      7.83,
      -5.800000000000001,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podAR"
  },
  {
   "name": "PodAR.Line",
   "role": "Brass line round the nozzle lip",
   "group": "Thruster pods",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3.05,
      3.05,
      3.05
     ],
     "pos": [
      7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      2.9,
      2.9,
      2.9
     ],
     "pos": [
      7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      7.83,
      -4.12,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      7.83,
      -6.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podAR"
  },
  {
   "name": "PodAL.Nozzle",
   "role": "Swivelling thruster nozzle with its bore",
   "group": "Thruster pods",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3,
      3,
      3
     ],
     "pos": [
      7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      1.4,
      2.2,
      2.2
     ],
     "pos": [
      7.83,
      -5.1000000000000005,
      -3.3
     ],
     "rot": [
      0,
      0,
      90
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      1,
      4
     ],
     "pos": [
      7.83,
      -5.800000000000001,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podAL"
  },
  {
   "name": "PodAL.Line",
   "role": "Brass line round the nozzle lip",
   "group": "Thruster pods",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3.05,
      3.05,
      3.05
     ],
     "pos": [
      7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      2.9,
      2.9,
      2.9
     ],
     "pos": [
      7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      7.83,
      -4.12,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      7.83,
      -6.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podAL"
  },
  {
   "name": "PodBR.Nozzle",
   "role": "Swivelling thruster nozzle with its bore",
   "group": "Thruster pods",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3,
      3,
      3
     ],
     "pos": [
      -7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      1.4,
      2.2,
      2.2
     ],
     "pos": [
      -7.83,
      -5.1000000000000005,
      3.3
     ],
     "rot": [
      0,
      0,
      90
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      1,
      4
     ],
     "pos": [
      -7.83,
      -5.800000000000001,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podBR"
  },
  {
   "name": "PodBR.Line",
   "role": "Brass line round the nozzle lip",
   "group": "Thruster pods",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3.05,
      3.05,
      3.05
     ],
     "pos": [
      -7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      2.9,
      2.9,
      2.9
     ],
     "pos": [
      -7.83,
      -4.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      -7.83,
      -4.12,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      -7.83,
      -6.2,
      3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podBR"
  },
  {
   "name": "PodBL.Nozzle",
   "role": "Swivelling thruster nozzle with its bore",
   "group": "Thruster pods",
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3,
      3,
      3
     ],
     "pos": [
      -7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "negate",
     "size": [
      1.4,
      2.2,
      2.2
     ],
     "pos": [
      -7.83,
      -5.1000000000000005,
      -3.3
     ],
     "rot": [
      0,
      0,
      90
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      1,
      4
     ],
     "pos": [
      -7.83,
      -5.800000000000001,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podBL"
  },
  {
   "name": "PodBL.Line",
   "role": "Brass line round the nozzle lip",
   "group": "Thruster pods",
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "weight": "low",
   "prims": [
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      3.05,
      3.05,
      3.05
     ],
     "pos": [
      -7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "negate",
     "size": [
      2.9,
      2.9,
      2.9
     ],
     "pos": [
      -7.83,
      -4.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      -7.83,
      -4.12,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      4,
      2,
      4
     ],
     "pos": [
      -7.83,
      -6.2,
      -3.3
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": "podBL"
  },
  {
   "name": "FloorPlate",
   "role": "Cabin floor, cut to the tub",
   "group": "Cabin",
   "palette": "CharcoalWool",
   "material": "Fabric",
   "mat": "floor",
   "weight": "medium",
   "prims": [
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      6,
      9.959999999999999,
      10.36
     ],
     "pos": [
      0,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      20.36,
      9.959999999999999,
      10.36
     ],
     "pos": [
      3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Ball",
     "op": "add",
     "size": [
      20.36,
      9.959999999999999,
      10.36
     ],
     "pos": [
      -3,
      0,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      1.46,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "negate",
     "size": [
      30,
      8,
      16
     ],
     "pos": [
      0,
      -6.62,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SeatA1",
   "role": "Seat: cushion with a rolled front, back with a rolled top",
   "group": "Cabin",
   "palette": "ClubLeather",
   "material": "Leather",
   "mat": "leather",
   "weight": "low",
   "prims": [
    {
     "shape": "Block",
     "op": "add",
     "size": [
      1.8,
      0.45,
      2.6
     ],
     "pos": [
      3.8,
      -1.475,
      -2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.45,
      0.45
     ],
     "pos": [
      2.9,
      -1.475,
      -2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "add",
     "size": [
      0.45,
      2.05,
      2.6
     ],
     "pos": [
      4.9,
      -0.375,
      -2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.55,
      0.55
     ],
     "pos": [
      4.9,
      0.6499999999999999,
      -2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SeatA2",
   "role": "Seat: cushion with a rolled front, back with a rolled top",
   "group": "Cabin",
   "palette": "ClubLeather",
   "material": "Leather",
   "mat": "leather",
   "weight": "low",
   "prims": [
    {
     "shape": "Block",
     "op": "add",
     "size": [
      1.8,
      0.45,
      2.6
     ],
     "pos": [
      3.8,
      -1.475,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.45,
      0.45
     ],
     "pos": [
      2.9,
      -1.475,
      0
     ],
     "rot": [
      0,
      90,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "add",
     "size": [
      0.45,
      2.05,
      2.6
     ],
     "pos": [
      4.9,
      -0.375,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.55,
      0.55
     ],
     "pos": [
      4.9,
      0.6499999999999999,
      0
     ],
     "rot": [
      0,
      90,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SeatA3",
   "role": "Seat: cushion with a rolled front, back with a rolled top",
   "group": "Cabin",
   "palette": "ClubLeather",
   "material": "Leather",
   "mat": "leather",
   "weight": "low",
   "prims": [
    {
     "shape": "Block",
     "op": "add",
     "size": [
      1.8,
      0.45,
      2.6
     ],
     "pos": [
      3.8,
      -1.475,
      2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.45,
      0.45
     ],
     "pos": [
      2.9,
      -1.475,
      2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "add",
     "size": [
      0.45,
      2.05,
      2.6
     ],
     "pos": [
      4.9,
      -0.375,
      2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.55,
      0.55
     ],
     "pos": [
      4.9,
      0.6499999999999999,
      2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SeatB1",
   "role": "Seat: cushion with a rolled front, back with a rolled top",
   "group": "Cabin",
   "palette": "ClubLeather",
   "material": "Leather",
   "mat": "leather",
   "weight": "low",
   "prims": [
    {
     "shape": "Block",
     "op": "add",
     "size": [
      1.8,
      0.45,
      2.6
     ],
     "pos": [
      -3.8,
      -1.475,
      -2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.45,
      0.45
     ],
     "pos": [
      -2.9,
      -1.475,
      -2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "add",
     "size": [
      0.45,
      2.05,
      2.6
     ],
     "pos": [
      -4.9,
      -0.375,
      -2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.55,
      0.55
     ],
     "pos": [
      -4.9,
      0.6499999999999999,
      -2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SeatB2",
   "role": "Seat: cushion with a rolled front, back with a rolled top",
   "group": "Cabin",
   "palette": "ClubLeather",
   "material": "Leather",
   "mat": "leather",
   "weight": "low",
   "prims": [
    {
     "shape": "Block",
     "op": "add",
     "size": [
      1.8,
      0.45,
      2.6
     ],
     "pos": [
      -3.8,
      -1.475,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.45,
      0.45
     ],
     "pos": [
      -2.9,
      -1.475,
      0
     ],
     "rot": [
      0,
      90,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "add",
     "size": [
      0.45,
      2.05,
      2.6
     ],
     "pos": [
      -4.9,
      -0.375,
      0
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.55,
      0.55
     ],
     "pos": [
      -4.9,
      0.6499999999999999,
      0
     ],
     "rot": [
      0,
      90,
      0
     ]
    }
   ],
   "rig": null
  },
  {
   "name": "SeatB3",
   "role": "Seat: cushion with a rolled front, back with a rolled top",
   "group": "Cabin",
   "palette": "ClubLeather",
   "material": "Leather",
   "mat": "leather",
   "weight": "low",
   "prims": [
    {
     "shape": "Block",
     "op": "add",
     "size": [
      1.8,
      0.45,
      2.6
     ],
     "pos": [
      -3.8,
      -1.475,
      2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.45,
      0.45
     ],
     "pos": [
      -2.9,
      -1.475,
      2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    },
    {
     "shape": "Block",
     "op": "add",
     "size": [
      0.45,
      2.05,
      2.6
     ],
     "pos": [
      -4.9,
      -0.375,
      2.8
     ],
     "rot": [
      0,
      0,
      0
     ]
    },
    {
     "shape": "Cylinder",
     "op": "add",
     "size": [
      2.6,
      0.55,
      0.55
     ],
     "pos": [
      -4.9,
      0.6499999999999999,
      2.8
     ],
     "rot": [
      0,
      90,
      0
     ]
    }
   ],
   "rig": null
  }
 ],
 "parts": [
  {
   "name": "CruiseA.Nozzle",
   "role": "Cruise thruster nozzle",
   "group": "Cruise thrusters",
   "shape": "Cylinder",
   "size": [
    0.9,
    0.9,
    0.9
   ],
   "pos": [
    12.516710885000995,
    -1.95,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "CruiseA.Line",
   "role": "Brass line on the nozzle lip",
   "group": "Cruise thrusters",
   "shape": "Cylinder",
   "size": [
    0.05,
    0.94,
    0.94
   ],
   "pos": [
    12.836710885000993,
    -1.95,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "rig": null
  },
  {
   "name": "CruiseA.Glow",
   "role": "Exhaust glow",
   "group": "Cruise thrusters",
   "shape": "Cylinder",
   "size": [
    0.06,
    0.6,
    0.6
   ],
   "pos": [
    12.956710885000994,
    -1.95,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ThrusterGlow",
   "material": "Neon",
   "mat": "thruster",
   "rig": null,
   "glow": "cruiseA"
  },
  {
   "name": "CruiseB.Nozzle",
   "role": "Cruise thruster nozzle",
   "group": "Cruise thrusters",
   "shape": "Cylinder",
   "size": [
    0.9,
    0.9,
    0.9
   ],
   "pos": [
    -12.516710885000995,
    -1.95,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "CruiseB.Line",
   "role": "Brass line on the nozzle lip",
   "group": "Cruise thrusters",
   "shape": "Cylinder",
   "size": [
    0.05,
    0.94,
    0.94
   ],
   "pos": [
    -12.836710885000993,
    -1.95,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "rig": null
  },
  {
   "name": "CruiseB.Glow",
   "role": "Exhaust glow",
   "group": "Cruise thrusters",
   "shape": "Cylinder",
   "size": [
    0.06,
    0.6,
    0.6
   ],
   "pos": [
    -12.956710885000994,
    -1.95,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ThrusterGlow",
   "material": "Neon",
   "mat": "thruster",
   "rig": null,
   "glow": "cruiseB"
  },
  {
   "name": "Door1.HingeA",
   "role": "Hinge barrel",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    0.7,
    0.26,
    0.26
   ],
   "pos": [
    1.7,
    3.1649042864990693,
    0.8500000000000001
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "door1"
  },
  {
   "name": "Door1.StrutA",
   "role": "Gas strut from the hoop to the door",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    1,
    0.14,
    0.14
   ],
   "pos": [
    2.7,
    1.4,
    4
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": null,
   "strut": {
    "a": [
     3.15,
     0.9,
     4.740919251945946
    ],
    "b": [
     2.45,
     2,
     3.9748015828022285
    ],
    "door": "door1"
   }
  },
  {
   "name": "Door1.HingeB",
   "role": "Hinge barrel",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    0.7,
    0.26,
    0.26
   ],
   "pos": [
    -1.7,
    3.1649042864990693,
    0.8500000000000001
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "door1"
  },
  {
   "name": "Door1.StrutB",
   "role": "Gas strut from the hoop to the door",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    1,
    0.14,
    0.14
   ],
   "pos": [
    -2.7,
    1.4,
    4
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": null,
   "strut": {
    "a": [
     -3.15,
     0.9,
     4.740919251945946
    ],
    "b": [
     -2.45,
     2,
     3.9748015828022285
    ],
    "door": "door1"
   }
  },
  {
   "name": "Door2.HingeA",
   "role": "Hinge barrel",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    0.7,
    0.26,
    0.26
   ],
   "pos": [
    1.7,
    3.1649042864990693,
    -0.8500000000000001
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "door2"
  },
  {
   "name": "Door2.StrutA",
   "role": "Gas strut from the hoop to the door",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    1,
    0.14,
    0.14
   ],
   "pos": [
    2.7,
    1.4,
    -4
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": null,
   "strut": {
    "a": [
     3.15,
     0.9,
     -4.740919251945946
    ],
    "b": [
     2.45,
     2,
     -3.9748015828022285
    ],
    "door": "door2"
   }
  },
  {
   "name": "Door2.HingeB",
   "role": "Hinge barrel",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    0.7,
    0.26,
    0.26
   ],
   "pos": [
    -1.7,
    3.1649042864990693,
    -0.8500000000000001
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "door2"
  },
  {
   "name": "Door2.StrutB",
   "role": "Gas strut from the hoop to the door",
   "group": "Doors",
   "shape": "Cylinder",
   "size": [
    1,
    0.14,
    0.14
   ],
   "pos": [
    -2.7,
    1.4,
    -4
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": null,
   "strut": {
    "a": [
     -3.15,
     0.9,
     -4.740919251945946
    ],
    "b": [
     -2.45,
     2,
     -3.9748015828022285
    ],
    "door": "door2"
   }
  },
  {
   "name": "PodAR.Glow",
   "role": "Exhaust glow inside the nozzle",
   "group": "Thruster pods",
   "shape": "Cylinder",
   "size": [
    0.08,
    2.1,
    2.1
   ],
   "pos": [
    7.83,
    -4.65,
    3.3
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "ThrusterGlow",
   "material": "Neon",
   "mat": "thruster",
   "rig": "podAR",
   "glow": "pod"
  },
  {
   "name": "LegAR.Strut",
   "role": "Leg strut",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    1.9,
    0.4,
    0.4
   ],
   "pos": [
    4.4,
    -5.05,
    2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legAR"
  },
  {
   "name": "LegAR.Pad",
   "role": "Leg pad",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    0.2,
    1.5,
    1.5
   ],
   "pos": [
    4.4,
    -6.1000000000000005,
    2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legAR"
  },
  {
   "name": "PodAL.Glow",
   "role": "Exhaust glow inside the nozzle",
   "group": "Thruster pods",
   "shape": "Cylinder",
   "size": [
    0.08,
    2.1,
    2.1
   ],
   "pos": [
    7.83,
    -4.65,
    -3.3
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "ThrusterGlow",
   "material": "Neon",
   "mat": "thruster",
   "rig": "podAL",
   "glow": "pod"
  },
  {
   "name": "LegAL.Strut",
   "role": "Leg strut",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    1.9,
    0.4,
    0.4
   ],
   "pos": [
    4.4,
    -5.05,
    -2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legAL"
  },
  {
   "name": "LegAL.Pad",
   "role": "Leg pad",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    0.2,
    1.5,
    1.5
   ],
   "pos": [
    4.4,
    -6.1000000000000005,
    -2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legAL"
  },
  {
   "name": "PodBR.Glow",
   "role": "Exhaust glow inside the nozzle",
   "group": "Thruster pods",
   "shape": "Cylinder",
   "size": [
    0.08,
    2.1,
    2.1
   ],
   "pos": [
    -7.83,
    -4.65,
    3.3
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "ThrusterGlow",
   "material": "Neon",
   "mat": "thruster",
   "rig": "podBR",
   "glow": "pod"
  },
  {
   "name": "LegBR.Strut",
   "role": "Leg strut",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    1.9,
    0.4,
    0.4
   ],
   "pos": [
    -4.4,
    -5.05,
    2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legBR"
  },
  {
   "name": "LegBR.Pad",
   "role": "Leg pad",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    0.2,
    1.5,
    1.5
   ],
   "pos": [
    -4.4,
    -6.1000000000000005,
    2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legBR"
  },
  {
   "name": "PodBL.Glow",
   "role": "Exhaust glow inside the nozzle",
   "group": "Thruster pods",
   "shape": "Cylinder",
   "size": [
    0.08,
    2.1,
    2.1
   ],
   "pos": [
    -7.83,
    -4.65,
    -3.3
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "ThrusterGlow",
   "material": "Neon",
   "mat": "thruster",
   "rig": "podBL",
   "glow": "pod"
  },
  {
   "name": "LegBL.Strut",
   "role": "Leg strut",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    1.9,
    0.4,
    0.4
   ],
   "pos": [
    -4.4,
    -5.05,
    -2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legBL"
  },
  {
   "name": "LegBL.Pad",
   "role": "Leg pad",
   "group": "Legs",
   "shape": "Cylinder",
   "size": [
    0.2,
    1.5,
    1.5
   ],
   "pos": [
    -4.4,
    -6.1000000000000005,
    -2.6
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": "legBL"
  },
  {
   "name": "BenchA.Plinth",
   "role": "Bench base",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    2.2,
    0.9,
    7.8
   ],
   "pos": [
    3.8,
    -2.15,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "SeatA1.StitchSeat1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    3.8,
    -1.245,
    -3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA1.StitchBack1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    4.67,
    -0.30000000000000027,
    -3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA1.StitchSeat2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    3.8,
    -1.245,
    -2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA1.StitchBack2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    4.67,
    -0.30000000000000027,
    -2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA1.Belt",
   "role": "Lap belt",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.3,
    0.03,
    2.6
   ],
   "pos": [
    3.5,
    -1.23,
    -2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ClubLeather",
   "material": "Fabric",
   "mat": "belt",
   "rig": "belt"
  },
  {
   "name": "SeatA1.Buckle",
   "role": "Belt buckle",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.34,
    0.08,
    0.24
   ],
   "pos": [
    3.5,
    -1.2100000000000002,
    -2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": "belt"
  },
  {
   "name": "SeatA2.StitchSeat1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    3.8,
    -1.245,
    -0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA2.StitchBack1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    4.67,
    -0.30000000000000027,
    -0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA2.StitchSeat2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    3.8,
    -1.245,
    0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA2.StitchBack2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    4.67,
    -0.30000000000000027,
    0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA2.Belt",
   "role": "Lap belt",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.3,
    0.03,
    2.6
   ],
   "pos": [
    3.5,
    -1.23,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ClubLeather",
   "material": "Fabric",
   "mat": "belt",
   "rig": "belt"
  },
  {
   "name": "SeatA2.Buckle",
   "role": "Belt buckle",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.34,
    0.08,
    0.24
   ],
   "pos": [
    3.5,
    -1.2100000000000002,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": "belt"
  },
  {
   "name": "SeatA3.StitchSeat1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    3.8,
    -1.245,
    2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA3.StitchBack1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    4.67,
    -0.30000000000000027,
    2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA3.StitchSeat2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    3.8,
    -1.245,
    3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA3.StitchBack2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    4.67,
    -0.30000000000000027,
    3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatA3.Belt",
   "role": "Lap belt",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.3,
    0.03,
    2.6
   ],
   "pos": [
    3.5,
    -1.23,
    2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ClubLeather",
   "material": "Fabric",
   "mat": "belt",
   "rig": "belt"
  },
  {
   "name": "SeatA3.Buckle",
   "role": "Belt buckle",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.34,
    0.08,
    0.24
   ],
   "pos": [
    3.5,
    -1.2100000000000002,
    2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": "belt"
  },
  {
   "name": "GrabRailAR",
   "role": "Grab rail at the hoop",
   "group": "Cabin",
   "shape": "Cylinder",
   "size": [
    1.5,
    0.18,
    0.18
   ],
   "pos": [
    3.3,
    1.2,
    4.521064940268673
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "GrabRailAL",
   "role": "Grab rail at the hoop",
   "group": "Cabin",
   "shape": "Cylinder",
   "size": [
    1.5,
    0.18,
    0.18
   ],
   "pos": [
    3.3,
    1.2,
    -4.521064940268673
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "BenchB.Plinth",
   "role": "Bench base",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    2.2,
    0.9,
    7.8
   ],
   "pos": [
    -3.8,
    -2.15,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "SeatB1.StitchSeat1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    -3.8,
    -1.245,
    -3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB1.StitchBack1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    -4.67,
    -0.30000000000000027,
    -3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB1.StitchSeat2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    -3.8,
    -1.245,
    -2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB1.StitchBack2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    -4.67,
    -0.30000000000000027,
    -2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB1.Belt",
   "role": "Lap belt",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.3,
    0.03,
    2.6
   ],
   "pos": [
    -3.5,
    -1.23,
    -2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ClubLeather",
   "material": "Fabric",
   "mat": "belt",
   "rig": "belt"
  },
  {
   "name": "SeatB1.Buckle",
   "role": "Belt buckle",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.34,
    0.08,
    0.24
   ],
   "pos": [
    -3.5,
    -1.2100000000000002,
    -2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": "belt"
  },
  {
   "name": "SeatB2.StitchSeat1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    -3.8,
    -1.245,
    -0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB2.StitchBack1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    -4.67,
    -0.30000000000000027,
    -0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB2.StitchSeat2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    -3.8,
    -1.245,
    0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB2.StitchBack2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    -4.67,
    -0.30000000000000027,
    0.65
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB2.Belt",
   "role": "Lap belt",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.3,
    0.03,
    2.6
   ],
   "pos": [
    -3.5,
    -1.23,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ClubLeather",
   "material": "Fabric",
   "mat": "belt",
   "rig": "belt"
  },
  {
   "name": "SeatB2.Buckle",
   "role": "Belt buckle",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.34,
    0.08,
    0.24
   ],
   "pos": [
    -3.5,
    -1.2100000000000002,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": "belt"
  },
  {
   "name": "SeatB3.StitchSeat1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    -3.8,
    -1.245,
    2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB3.StitchBack1",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    -4.67,
    -0.30000000000000027,
    2.15
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB3.StitchSeat2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.7,
    0.02,
    0.04
   ],
   "pos": [
    -3.8,
    -1.245,
    3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB3.StitchBack2",
   "role": "Stitch line",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.02,
    1.8,
    0.04
   ],
   "pos": [
    -4.67,
    -0.30000000000000027,
    3.4499999999999997
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Charcoal",
   "material": "Fabric",
   "mat": "stitch",
   "rig": null
  },
  {
   "name": "SeatB3.Belt",
   "role": "Lap belt",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.3,
    0.03,
    2.6
   ],
   "pos": [
    -3.5,
    -1.23,
    2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "ClubLeather",
   "material": "Fabric",
   "mat": "belt",
   "rig": "belt"
  },
  {
   "name": "SeatB3.Buckle",
   "role": "Belt buckle",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    0.34,
    0.08,
    0.24
   ],
   "pos": [
    -3.5,
    -1.2100000000000002,
    2.8
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Stainless",
   "material": "Metal",
   "mat": "steel",
   "rig": "belt"
  },
  {
   "name": "GrabRailBR",
   "role": "Grab rail at the hoop",
   "group": "Cabin",
   "shape": "Cylinder",
   "size": [
    1.5,
    0.18,
    0.18
   ],
   "pos": [
    -3.3,
    1.2,
    4.521064940268673
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "GrabRailBL",
   "role": "Grab rail at the hoop",
   "group": "Cabin",
   "shape": "Cylinder",
   "size": [
    1.5,
    0.18,
    0.18
   ],
   "pos": [
    -3.3,
    1.2,
    -4.521064940268673
   ],
   "rot": [
    0,
    0,
    90
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "Console.Base",
   "role": "Low centre console",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1,
    1.1,
    3.2
   ],
   "pos": [
    0,
    -2.05,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Lacquer",
   "material": "SmoothPlastic",
   "mat": "lacquer",
   "rig": null
  },
  {
   "name": "Console.Line",
   "role": "Brass line under the top",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.06,
    0.04,
    3.26
   ],
   "pos": [
    0,
    -1.48,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Brass",
   "material": "Metal",
   "mat": "brass",
   "rig": null
  },
  {
   "name": "Console.Top",
   "role": "Black-stone top",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    1.4,
    0.15,
    3.8
   ],
   "pos": [
    0,
    -1.385,
    0
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "BlackStone",
   "material": "Slate",
   "mat": "stone",
   "rig": null
  },
  {
   "name": "CabinLightR",
   "role": "Warm light strip under the spine",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    7,
    0.06,
    0.16
   ],
   "pos": [
    0,
    2.8649042864990695,
    0.45
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Glow",
   "material": "Neon",
   "mat": "warm",
   "rig": null
  },
  {
   "name": "CabinLightL",
   "role": "Warm light strip under the spine",
   "group": "Cabin",
   "shape": "Block",
   "size": [
    7,
    0.06,
    0.16
   ],
   "pos": [
    0,
    2.8649042864990695,
    -0.45
   ],
   "rot": [
    0,
    0,
    0
   ],
   "palette": "Glow",
   "material": "Neon",
   "mat": "warm",
   "rig": null
  }
 ],
 "rigs": {
  "door1": {
   "kind": "hinge",
   "point": [
    0,
    3.2649042864990694,
    0.8
   ],
   "axis": [
    1,
    0,
    0
   ],
   "openDeg": 72
  },
  "door2": {
   "kind": "hinge",
   "point": [
    0,
    3.2649042864990694,
    -0.8
   ],
   "axis": [
    1,
    0,
    0
   ],
   "openDeg": -72
  },
  "podAR": {
   "kind": "swivel",
   "point": [
    7.83,
    -4.2,
    3.3
   ],
   "axis": [
    0,
    0,
    1
   ],
   "rangeDeg": 30
  },
  "legAR": {
   "kind": "slide",
   "axis": [
    0,
    1,
    0
   ],
   "travel": 1.95
  },
  "podAL": {
   "kind": "swivel",
   "point": [
    7.83,
    -4.2,
    -3.3
   ],
   "axis": [
    0,
    0,
    1
   ],
   "rangeDeg": 30
  },
  "legAL": {
   "kind": "slide",
   "axis": [
    0,
    1,
    0
   ],
   "travel": 1.95
  },
  "podBR": {
   "kind": "swivel",
   "point": [
    -7.83,
    -4.2,
    3.3
   ],
   "axis": [
    0,
    0,
    1
   ],
   "rangeDeg": 30
  },
  "legBR": {
   "kind": "slide",
   "axis": [
    0,
    1,
    0
   ],
   "travel": 1.95
  },
  "podBL": {
   "kind": "swivel",
   "point": [
    -7.83,
    -4.2,
    -3.3
   ],
   "axis": [
    0,
    0,
    1
   ],
   "rangeDeg": 30
  },
  "legBL": {
   "kind": "slide",
   "axis": [
    0,
    1,
    0
   ],
   "travel": 1.95
  },
  "belt": {
   "kind": "belt",
   "note": "buckles when the rider sits"
  }
 },
 "points": [
  {
   "name": "Door1.RideAt",
   "role": "Boarding point outside Door1",
   "pos": [
    0,
    -6.2,
    8
   ],
   "faces": [
    0,
    0,
    -1
   ]
  },
  {
   "name": "Door2.RideAt",
   "role": "Boarding point outside Door2",
   "pos": [
    0,
    -6.2,
    -8
   ],
   "faces": [
    0,
    0,
    1
   ]
  }
 ],
 "ground": -6.2,
 "size": [
  27,
  8.6,
  11
 ]
}]]
