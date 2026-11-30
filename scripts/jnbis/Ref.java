import java.nio.file.Files;
import java.nio.file.Path;

import org.jnbis.api.Jnbis;

// Writes <name>.raw (8-bit grayscale pixels) for each WSQ file, for tests/decoder.rs.
public class Ref {
    public static void main(String[] args) throws Exception {
        Path out = Path.of(args[0]);
        for (int i = 1; i < args.length; i++) {
            Path in = Path.of(args[i]);
            var bitmap = Jnbis.wsq().decode(Files.readAllBytes(in)).asBitmap();
            Files.write(out.resolve(in.getFileName() + ".raw"), bitmap.getPixels());
            System.out.println(in.getFileName() + " " + bitmap.getWidth() + "x" + bitmap.getHeight());
        }
    }
}
