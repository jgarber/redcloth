// Both the browser and Node.js provide a DefaultRubyVM implementation.
export async function createRenderer(module, instantiate) {
  const { vm } = await instantiate(module);
  const render = vm.eval(`
    require "/bundle/setup"
    require "redcloth"
    raise "Expected the native RedCloth scanner compiled to Wasm" unless RedCloth::EXTENSION_LANGUAGE == "C"

    ->(textile, options) do
      RedCloth.new(textile.to_s, options.to_s.split(",").map(&:to_sym)).to_html
    end
  `);

  return (textile, options = []) => {
    return render.call("call", vm.wrap(textile), vm.wrap(options.join(","))).toString();
  };
}
