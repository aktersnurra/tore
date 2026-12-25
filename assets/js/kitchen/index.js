/* The kitchen on screen, as one script the `Kitchen` hook fetches when it's first needed. */
import { T } from "./core";
import "./draw";
import "./heat";
import "./library";
import "./scores";
import "./sides";
import "./plan";
import "./dinner";
import "./kitchen";
import { mount } from "./table";

// A dish on a page's plate, when nobody has drawn it yet: the same sketch it has on the table.
const sketch = ({ cuts, ...dish }) => (T.learnFoods(cuts), T.dishSrc(T.sketch(dish)));
window.ToreKitchen = { mount, sketch };
