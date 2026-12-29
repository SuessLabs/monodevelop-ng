using System;
using System.Collections.Generic;
using System.IO;
using System.Threading;
using ICSharpCode.SharpZipLib.Zip;
using ICSharpCode.SharpZipLib.Zip.Compression;

namespace MonoDevelop.AspNetCore.Commands
{
  static class PublishedExecutableArchives
  {
    public static void Create (string publishDirectory, CancellationToken cancellationToken)
    {
      var directories = new Stack<DirectoryInfo> ();
      directories.Push (new DirectoryInfo (publishDirectory));
      var buffer = new byte [81920];
      while (directories.Count > 0) {
        cancellationToken.ThrowIfCancellationRequested ();
        foreach (var entry in directories.Pop ().EnumerateFileSystemInfos ()) {
          if ((entry.Attributes & FileAttributes.ReparsePoint) != 0)
            continue;
          if (entry is DirectoryInfo directory)
            directories.Push (directory);
          else if (entry.Extension.Equals (".exe", StringComparison.OrdinalIgnoreCase))
            CreateArchive (entry.FullName, buffer, cancellationToken);
        }
      }
    }

    static void CreateArchive (string executable, byte[] buffer, CancellationToken cancellationToken)
    {
      cancellationToken.ThrowIfCancellationRequested ();
      var archive = executable + ".zip";
      var temporaryArchive = archive + "." + Guid.NewGuid ().ToString ("N") + ".tmp";
      try {
        using (var source = File.OpenRead (executable))
        using (var output = new ZipOutputStream (File.Open (temporaryArchive, FileMode.CreateNew))) {
          output.SetLevel (Deflater.BEST_COMPRESSION);
          output.PutNextEntry (new ZipEntry (Path.GetFileName (executable)) { Size = source.Length });
          int bytesRead;
          while ((bytesRead = source.Read (buffer, 0, buffer.Length)) != 0) {
            cancellationToken.ThrowIfCancellationRequested ();
            output.Write (buffer, 0, bytesRead);
          }
          output.CloseEntry ();
        }
        cancellationToken.ThrowIfCancellationRequested ();
        if (File.Exists (archive))
          File.Replace (temporaryArchive, archive, null);
        else
          File.Move (temporaryArchive, archive);
      } finally {
        File.Delete (temporaryArchive);
      }
    }
  }
}
