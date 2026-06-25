#include <vic/math/SS.h>
#include <vic/math/scalar_functor.hpp>
#include <vic/xml/document.hpp>

#include <cmath>
#include <iostream>
#include <sstream>
#include <string>

namespace {

double quadratic_objective(void*, double* x) {
  const double dx = x[0] - 2.0;
  const double dy = x[1] + 1.0;
  return dx * dx + dy * dy;
}

class sum_functor : public vic::math::scalar_functor<double, double> {
public:
  sum_functor() : vic::math::scalar_functor<double, double>(2) {}

  double operator()(const double* x) const {
    return x[0] + x[1];
  }
};

int fail(const std::string& message) {
  std::cerr << "SDK smoke failed: " << message << std::endl;
  return 1;
}

int check_math() {
  double args[2] = {2.0, -1.0};
  SS* problem = SSnew(0, quadratic_objective, 2, 1, 1, 2, 0);
  if (!problem) {
    return fail("SSnew returned null");
  }

  const double value = problem->evaluate(problem->userdata, args);
  const float random_value = SSrandNum(problem);
  SSdelete(problem);

  if (std::fabs(value) > 1e-12) {
    return fail("vic_math objective callback returned unexpected value");
  }
  if (!(random_value >= 0.0f && random_value <= 1.0f)) {
    return fail("vic_math random generator returned value outside [0, 1]");
  }

  sum_functor fn;
  const double sum_args[2] = {3.0, 4.0};
  if (fn.arg_dimension() != 2 || std::fabs(fn(sum_args) - 7.0) > 1e-12) {
    return fail("vic::math::scalar_functor contract changed");
  }

  return 0;
}

int check_xml() {
  std::istringstream input(
      "<root version=\"7\"><child value=\"42\">99</child></root>");
  vic::xml::document doc;
  doc.parse(input);
  if (doc.error()) {
    return fail(std::string("vic_xml parse error: ") + doc.error_msg());
  }

  vic::xml::node_iterator root = doc.first_root("root");
  if (root.is_null() || root.tag() != "root") {
    return fail("vic_xml root lookup failed");
  }
  if (root.attributei("version") != 7) {
    return fail("vic_xml integer attribute conversion failed");
  }

  vic::xml::node_iterator child = root.down();
  if (child.is_null() || child.tag() != "child") {
    return fail("vic_xml child traversal failed");
  }
  if (child.attributei("value") != 42) {
    return fail("vic_xml child attribute conversion failed");
  }

  vic::xml::node_iterator text = child.down();
  if (text.is_null() || !text.is_text_node() || text.texti() != 99) {
    return fail("vic_xml text node conversion failed");
  }

  return 0;
}

}  // namespace

int main() {
  if (int status = check_math()) {
    return status;
  }
  if (int status = check_xml()) {
    return status;
  }
  std::cout << "SDK smoke passed: vic_base_math and vic_base_xml" << std::endl;
  return 0;
}
