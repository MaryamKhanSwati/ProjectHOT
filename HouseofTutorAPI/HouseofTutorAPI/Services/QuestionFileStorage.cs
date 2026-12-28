namespace HouseofTutorAPI.Services;

/// <summary>
/// The tutor's question paper for an assessment: at most one file, kept outside wwwroot
/// in a folder named after the assessment, so the database needs no new column.
/// </summary>
public sealed class QuestionFileStorage
{
    private readonly string root;
    public QuestionFileStorage(IWebHostEnvironment env) =>
        root = Path.Combine(env.ContentRootPath, "PrivateUploads", "Questions");

    private string Folder(int assessmentId) => Path.Combine(root, assessmentId.ToString());

    /// <summary>Full path of the file, or null if none was attached.</summary>
    public string? Find(int assessmentId) =>
        Directory.Exists(Folder(assessmentId))
            ? Directory.EnumerateFiles(Folder(assessmentId)).FirstOrDefault()
            : null;

    public string? Name(int assessmentId) => Path.GetFileName(Find(assessmentId));

    /// <summary>Replaces any earlier file. Validate with SubmissionStorage.Validate first.</summary>
    public async Task Save(int assessmentId, IFormFile file)
    {
        var name = Path.GetFileName(file.FileName);
        var extension = Path.GetExtension(name);
        var stem = Path.GetFileNameWithoutExtension(name);
        if (stem.Length > 100) name = stem[..100] + extension;

        Delete(assessmentId);
        Directory.CreateDirectory(Folder(assessmentId));
        await using var target = File.Create(Path.Combine(Folder(assessmentId), name));
        await file.CopyToAsync(target);
    }

    public void Delete(int assessmentId)
    {
        if (Directory.Exists(Folder(assessmentId))) Directory.Delete(Folder(assessmentId), true);
    }
}
