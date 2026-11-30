#!/usr/bin/env python3
import aws_cdk as cdk

from pedalcity_stack import PedalCityStack

app = cdk.App()
PedalCityStack(
    app,
    "PedalCityStack",
    env=cdk.Environment(
        account=app.node.try_get_context("account"),
        region=app.node.try_get_context("region"),
    ),
)
app.synth()
