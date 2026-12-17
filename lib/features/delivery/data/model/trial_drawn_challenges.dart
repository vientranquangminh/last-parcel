import 'delivery_trial.dart';

TrialPoint _point(int x, int y) => (x: x, y: y);
TrialStreet _road(String from, String to, {bool rough = false}) =>
    (from: from, to: to, rough: rough);

DeliveryTrial? drawnChallenge(int number, TrialVehicle vehicle) =>
    switch (number) {
      10 => _canalCrossing(vehicle),
      11 => _hillsideWorks(vehicle),
      _ => null,
    };

DeliveryTrial _canalCrossing(TrialVehicle vehicle) => DeliveryTrial(
  number: 10,
  seconds: 86,
  vehicle: vehicle,
  goals: const [4, 4, 4],
  parcels: const [
    TrialParcel(TrialPlace.bakery, 21),
    TrialParcel(TrialPlace.pier, 36),
    TrialParcel(TrialPlace.market, 52, opensAt: 24),
    TrialParcel(TrialPlace.clinic, 69, opensAt: 43),
  ],
  points: {
    trialDepot: _point(-14, 0),
    'westNorth': _point(-14, -6),
    'bakery': _point(-14, 4),
    'westSouth': _point(-14, 8),
    'pier': _point(0, -6),
    'midSouth': _point(0, 8),
    'market': _point(13, -6),
    'clinic': _point(13, 1),
    'eastSouth': _point(13, 8),
  },
  buildings: {
    TrialPlace.bakery: _point(-17, 4),
    TrialPlace.pier: _point(0, -9),
    TrialPlace.market: _point(16, -6),
    TrialPlace.clinic: _point(16, 1),
  },
  streets: [
    _road(trialDepot, 'westNorth'),
    _road(trialDepot, 'bakery'),
    _road('bakery', 'westSouth'),
    _road('westNorth', 'pier'),
    _road('pier', 'market'),
    _road('pier', 'midSouth'),
    _road('westSouth', 'midSouth'),
    _road('midSouth', 'eastSouth'),
    _road('eastSouth', 'clinic'),
    _road('clinic', 'market'),
  ],
  islands: const [
    TrialIsland(-14, 1, 10, 24, [(-17, -3), (-17, 8)]),
    TrialIsland(0, 1, 9, 24, [(2, 1), (-2, 6)]),
    TrialIsland(13, 1, 12, 24, [(15, 6), (17, -1)]),
  ],
  passes: const [TrialPass('westNorth', 'pier', 4)],
);

DeliveryTrial _hillsideWorks(TrialVehicle vehicle) => DeliveryTrial(
  number: 11,
  seconds: 93,
  vehicle: vehicle,
  goals: const [5, 5, 5],
  parcels: const [
    TrialParcel(TrialPlace.factory, 15),
    TrialParcel(TrialPlace.clinic, 48, opensAt: 25),
    TrialParcel(TrialPlace.bakery, 61, slots: 2),
    TrialParcel(TrialPlace.florist, 72, fragile: true),
    TrialParcel(TrialPlace.market, 85, opensAt: 52),
  ],
  points: {
    trialDepot: _point(-13, 7),
    'yard': _point(-4, 7),
    'factory': _point(9, 7),
    'clinic': _point(-13, -1),
    'bend': _point(-4, -1),
    'florist': _point(9, -1),
    'eastTurn': _point(15, -1),
    'westCrest': _point(-13, -10),
    'bakery': _point(-4, -10),
    'market': _point(9, -10),
    'eastCrest': _point(15, -10),
  },
  buildings: {
    TrialPlace.factory: _point(12, 7),
    TrialPlace.clinic: _point(-17, -1),
    TrialPlace.bakery: _point(-4, -13),
    TrialPlace.florist: _point(9, 2),
    TrialPlace.market: _point(9, -13),
  },
  streets: [
    _road(trialDepot, 'yard'),
    _road('yard', 'factory', rough: true),
    _road('yard', 'bend'),
    _road('factory', 'florist'),
    _road(trialDepot, 'clinic'),
    _road('clinic', 'bend'),
    _road('clinic', 'westCrest'),
    _road('westCrest', 'bakery'),
    _road('bakery', 'bend'),
    _road('bend', 'florist'),
    _road('florist', 'market'),
    _road('florist', 'eastTurn'),
    _road('eastTurn', 'eastCrest'),
    _road('eastCrest', 'market'),
    _road('market', 'bakery'),
  ],
  islands: const [
    TrialIsland(0, -3, 38, 26, [(-9, 3), (3, 4), (-9, -6), (14, -6)]),
  ],
  closures: const [
    TrialGate('bend', 'florist', 12, 33),
    TrialGate('bakery', 'market', 26, 49),
  ],
);
