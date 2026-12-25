import { T } from "./core";

/* Things that go with dinner. They are ordinary recipes, only small. */
{
  const s = (move, food, to, text, how = "", more = {}) => ({
      do: move,
      food: [].concat(food || []),
      to,
      text,
      how,
      ...more,
    }),
    one = (...steps) => [{ name: "", steps }];
  Object.assign(T.dishes, {
    pressgurka: {
      name: "Pressgurka",
      min: 25,
      side: true,
      art: ["cucumber", "parsley", "sugar"],
      buy: [],
      parts: [["cucumber", "1 st"], ["vinegar", "2 msk"], ["sugar", "2 msk"], ["parsley", "1 näve"]],
    },
    gronsallad: {
      name: "Grönsallad",
      min: 6,
      side: true,
      art: ["lettuce", "tomato", "cucumber"],
      buy: [],
      parts: [["lettuce", "1 st"], ["cucumber", "1 st"], ["tomato", "3 st"], ["olive_oil", "1 msk"]],
    },
    vitloksbrod: {
      name: "Vitlöksbröd",
      min: 18,
      side: true,
      art: ["baguette", "garlic", "parsley"],
      buy: [],
      parts: [["baguette", "1 st"], ["butter", "100 g"], ["garlic", "3 klyftor"], ["parsley", "1 näve"]],
    },
    morotter: {
      name: "Rostade morötter",
      short: "Morötter",
      min: 35,
      side: true,
      art: ["carrot", "honey", "thyme"],
      buy: [],
      parts: [["carrot", "8 st"], ["honey", "1 msk"], ["olive_oil", "1 msk"]],
    },
    kokris: {
      name: "Ris",
      min: 20,
      side: true,
      art: ["rice", "parsley", "rice"],
      buy: [],
      parts: [["rice", "4 dl"]],
    },
    smulpaj: {
      name: "Smulpaj",
      min: 45,
      side: true,
      late: 20,
      art: ["apple", "oats", "sugar"],
      buy: [],
      parts: [["apple", "5 st"], ["oats", "2 dl"], ["flour", "1 dl"], ["sugar", "1 dl"], ["butter", "125 g"]],
    },
  });
  Object.assign(T.scores, {
    pressgurka: one(
      s("chop", "cucumber", "bowl", "Hyvla gurkan tunt.", "1 gurka"),
      s(
        "pour",
        ["vinegar", "sugar", "salt"],
        "bowl",
        "Häll på ättika, socker och salt.",
        "2 msk, 2 msk, 1 krm",
      ),
      s("wait", null, "bowl", "Låt gurkan dra.", "", { min: 20 }),
      s("pour", "parsley", "bowl", "Strö över hackad persilja."),
    ),
    gronsallad: one(
      s(
        "chop",
        ["lettuce", "cucumber", "tomato"],
        "bowl",
        "Skär salladen.",
        "1 huvud, en halv gurka, 3 tomater",
      ),
      s("pour", "olive_oil", "bowl", "Ringla över oljan.", "1 msk"),
    ),
    vitloksbrod: one(
      s("chop", "garlic", "bowl", "Finhacka vitlöken.", "3 klyftor"),
      s("drop", "butter", "bowl", "Lägg i mjukt smör.", "100 g"),
      s("pour", "parsley", "bowl", "Ner med hackad persilja.", "1 näve"),
      s("mix", null, "bowl", "Rör ihop vitlökssmöret."),
      s("chop", "baguette", "dish", "Skär baguetten i skivor.", "1 st"),
      s("tip", null, "dish", "Bred på vitlökssmöret.", "", { from: "bowl" }),
      s("bake", null, "dish", "Rosta brödet.", "225 grader", { min: 8, out: "Ta ut vitlöksbrödet." }),
    ),
    morotter: one(
      s("chop", "carrot", "dish", "Skär morötterna i bitar.", "8 st"),
      s("pour", ["honey", "olive_oil"], "dish", "Ringla över honung och olja.", "1 msk av varje"),
      s("bake", null, "dish", "Rosta morötterna.", "225 grader", { min: 25, out: "Ta ut morötterna." }),
    ),
    kokris: one(
      s("pour", ["water", "rice"], "saucepan", "Häll vatten och ris i kastrullen.", "8 dl och 4 dl"),
      s("wait", null, "saucepan", "Koka riset under lock.", "", { min: 18 }),
    ),
    smulpaj: one(
      s("chop", "apple", "dish", "Skiva äpplena.", "5 st"),
      s("pour", ["flour", "oats", "sugar"], "bowl", "Mjöl, havre och socker i bunken.", "1 dl, 2 dl, 1 dl"),
      s("drop", "butter", "bowl", "Lägg i smöret.", "125 g"),
      s("mix", null, "bowl", "Nyp ihop till smulor."),
      s("tip", null, "dish", "Strö smulorna över äpplena.", "", { from: "bowl" }),
      s("bake", null, "dish", "Grädda pajen medan ni äter.", "200 grader", { min: 30 }),
    ),
  });
  for (const k of ["pressgurka", "gronsallad", "vitloksbrod", "morotter", "kokris", "smulpaj"]) {
    Object.assign(T.dishes[k], {
      draw: T.drawings[k],
      lacks: [],
      waits: [],
      simple: true,
      raw: JSON.stringify({ id: k, simple: true }),
    });
  }
  // What is offered to a dish: nothing it already has. The household's own sides come first, then the simple ones.
  T.sidesFor = (id, have = []) => {
    const own = new Set(T.dishes[id].parts.map((p) => p[0])),
      dup = {
        gronsallad: ["lettuce"],
        kokris: ["rice", "pasta", "noodles", "potato", "tortilla"],
        morotter: ["carrot"],
        vitloksbrod: ["bread", "tortilla"],
        pressgurka: ["cucumber"],
      };
    // What's cooked in a pot has its own sauce.
    const pot = (T.scores[id] || []).some((p) => p.steps.some((s) => s.to === "pot"));
    const theirs = pot
        ? []
        : Object.keys(T.dishes).filter((k) => T.dishes[k].type === "component" && k !== id).slice(0, 2),
      simple = ["pressgurka", "gronsallad", "vitloksbrod", "morotter", "kokris"].filter((k) =>
        !(dup[k] || []).some((f) => own.has(f))
      );
    return [...new Set([...have, ...theirs, ...simple])].filter((k) => k !== "smulpaj").slice(0, 3).concat(
      "smulpaj",
    );
  };
}
