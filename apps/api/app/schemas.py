"""Public wire contract. Never inherit these DTOs from Studio author data."""
from typing import Annotated, Literal
from pydantic import BaseModel, ConfigDict, Field, UUID4

Slug = Annotated[str, Field(pattern="^[a-z][a-z0-9_-]{0,63}$")]


class Strict(BaseModel):
    model_config = ConfigDict(extra="forbid")


class Start(Strict):
    case_id: Slug
    request_id: UUID4


class SelectChoice(Strict):
    choice_id: Slug
    request_id: UUID4
    expected_seq: int = Field(ge=0, strict=True)


class Listing(Strict):
    case_id: str
    title: str
    description: str
    version: int


class Scene(Strict):
    id: str
    title: str
    body: str
    kind: Literal["normal", "ending"]


class Choice(Strict):
    id: str
    label: str


class Post(Strict):
    id: str
    name: str
    handle: str
    time: str
    body: str
    parent: str


class DM(Strict):
    id: str
    name: str
    question: str
    reply: str


class Mission(Strict):
    id: str
    title: str
    question: str
    hints: list[str]


class Note(Strict):
    id: str
    title: str
    fact: str
    limit: str


class PublicState(Strict):
    run_id: str
    case_id: str
    title: str
    version: int
    seq: int
    scene: Scene
    choices: list[Choice]
    posts: list[Post]
    dms: list[DM]
    missions: list[Mission]
    notes: list[Note]


class Started(Strict):
    token: str
    state: PublicState
