import 'delivery_plan.dart';

const prototypeStartingCoins = 50;
const prototypeShiftMinutes = 180.0;
const prototypeBicycle = DeliveryVehicle(
  tag: 'bicycle',
  speedKph: 15,
  capacity: 2,
  costPerKm: 0,
);
const prototypeOffers = [
  DeliveryOrder(
    id: 'market',
    destinationNodeId: 'market',
    type: OrderType.standard,
    size: 1,
    reward: 30,
    deadlineMinutes: 120,
  ),
  DeliveryOrder(
    id: 'bakery',
    destinationNodeId: 'bakery',
    type: OrderType.express,
    size: 1,
    reward: 55,
    deadlineMinutes: 43,
  ),
  DeliveryOrder(
    id: 'flower',
    destinationNodeId: 'flower',
    type: OrderType.fragile,
    size: 2,
    reward: 62,
    deadlineMinutes: 95,
  ),
];
