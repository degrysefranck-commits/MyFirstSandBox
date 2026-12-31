"""Settings for the coaching app: the model the coach speaks with."""

from env._base import BaseEnv


class Env(BaseEnv):
    coach_model: str = "mistral-medium-latest"


env = Env()
