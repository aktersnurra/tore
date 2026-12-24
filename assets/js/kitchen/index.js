/* The kitchen on screen, as one script the `Kitchen` hook fetches when it's first needed. */
import "./draw";
import "./heat";
import "./library";
import "./scores";
import "./sides";
import "./plan";
import "./dinner";
import "./kitchen";
import { mount } from "./table";

window.ToreKitchen = { mount };
