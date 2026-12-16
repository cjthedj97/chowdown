# frozen_string_literal: true

require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

class RecipeSchemaMigrationTest < Minitest::Test
  SCRIPT = File.expand_path('../scripts/migrate-recipe-schema.rb', __dir__)

  def setup
    @root = Dir.mktmpdir('recipe-schema-migration')
    @recipes = File.join(@root, '_recipes')
    FileUtils.mkdir_p(@recipes)
    @recipe_path = File.join(@recipes, 'sample.md')
  end

  def teardown
    FileUtils.remove_entry(@root) if @root && File.exist?(@root)
  end

  def test_dry_run_reports_changes_without_modifying_recipe
    original = "---\nlayout: recipe\ntitle: Soup\n---\nBody stays as-is.\n"
    File.write(@recipe_path, original)

    stdout, stderr, status = run_script

    assert status.success?, "expected success; stdout=#{stdout.inspect}, stderr=#{stderr.inspect}"
    assert_includes stdout, 'Recipe schema migration dry run.'
    assert_includes stdout, 'Would update: 1'
    assert_equal original, File.read(@recipe_path)
  end

  def test_fix_adds_schema_after_layout_and_preserves_recipe_content
    original = "---\nlayout: recipe\ntitle: Soup\n---\nBody stays as-is.\n"
    expected = "---\nlayout: recipe\nrecipe_schema: 1\ntitle: Soup\n---\nBody stays as-is.\n"
    File.write(@recipe_path, original)

    stdout, stderr, status = run_script('--fix', '_recipes/sample.md')

    assert status.success?, "expected success; stdout=#{stdout.inspect}, stderr=#{stderr.inspect}"
    assert_includes stdout, 'Updated: 1'
    assert_equal expected, File.read(@recipe_path)
  end

  def test_invalid_front_matter_is_reported_without_modification
    original = "---\nlayout: recipe\ntitle: Incomplete\n"
    File.write(@recipe_path, original)

    stdout, stderr, status = run_script('--fix', '_recipes/sample.md')

    assert_equal 1, status.exitstatus, "stdout=#{stdout.inspect}, stderr=#{stderr.inspect}"
    assert_includes stdout, 'Skipped, missing valid front matter: 1'
    assert_equal original, File.read(@recipe_path)
  end

  def test_paths_outside_recipes_are_ignored
    docs = File.join(@root, 'docs')
    FileUtils.mkdir_p(docs)
    doc_path = File.join(docs, 'not-a-recipe.md')
    original = "---\ntitle: Documentation\n---\n"
    File.write(doc_path, original)

    stdout, stderr, status = run_script('--fix', 'docs/not-a-recipe.md')

    assert status.success?, "expected success; stdout=#{stdout.inspect}, stderr=#{stderr.inspect}"
    assert_includes stdout, 'Files scanned: 0'
    assert_equal original, File.read(doc_path)
  end

  private

  def run_script(*args)
    Open3.capture3(RbConfig.ruby, SCRIPT, *args, chdir: @root)
  end
end
