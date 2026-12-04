"""Deterministic fixed-lot example for the ordinary scenario picker."""

from copy import deepcopy
from datetime import timedelta

from aps.unified._schema import PlanningModel
from aps.unified.scenarios import _discrete


def generate(*, seed: int = 0) -> PlanningModel:
    model = _discrete.generate(seed=seed)
    machine = model.entities[1]
    machine.fields["serial"] = "CNC-01"
    cut = model.rules[0]
    cut.rule_id = "cut"
    cut.batch_min = cut.batch_max = 5
    cut.produce["component"].conditions["type"] = "blank_each"
    cut.produce_batch["machine"].conditions.update(machine.fields)
    finish = deepcopy(cut)
    finish.rule_id = "finish"
    finish.consume["steel"].conditions["type"] = "blank_each"
    finish.produce["component"].conditions["type"] = "component_each"
    finish.duration_s = 120
    model.rules = [finish, cut]  # Input order is not a precedence constraint.
    model.planning_horizon_s = 1800
    model.orders[0].deadline = model.planning_start + timedelta(minutes=20)
    return model
